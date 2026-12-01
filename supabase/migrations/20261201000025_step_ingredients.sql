-- Suroviny u kroků postupu: ke každému kroku se uloží, které suroviny se
-- v něm použijí – pořadí v seznamu surovin a název ([{"i": 0, "n": "Sůl"}]).
-- Název slouží jako kontrola: když se pořadí surovin změní, aplikace
-- najde surovinu podle názvu. null = nepřiřazeno (aplikace odhadne z textu),
-- [] = krok bez surovin.
--
-- Suroviny, množství ani text postupu se nemění. Starší verze aplikace
-- sloupec neznají a při uložení receptu ho nechají prázdný (null), takže
-- se pak suroviny u kroku jen odhadnou z textu. Migrace je idempotentní.

alter table public.recipe_steps
  add column if not exists ingredient_refs jsonb;

alter table public.recipe_steps
  drop constraint if exists recipe_steps_ingredient_refs_check,
  add constraint recipe_steps_ingredient_refs_check check (
    ingredient_refs is null
    or (jsonb_typeof(ingredient_refs) = 'array' and jsonb_array_length(ingredient_refs) <= 60)
  );

-- Očištění od klienta: jen pole objektů {i: celé číslo ≥ 0, n: text}.
create or replace function public.clean_step_refs(p jsonb)
returns jsonb
language sql
immutable
set search_path to 'public'
as $function$
  select case when jsonb_typeof(p) <> 'array' or p is null then null else coalesce((
    select jsonb_agg(jsonb_build_object('i', (e->>'i')::integer, 'n', left(coalesce(e->>'n', ''), 200))
                     order by o)
    from jsonb_array_elements(p) with ordinality as x(e, o)
    where jsonb_typeof(e) = 'object'
      and coalesce(e->>'i', '') ~ '^[0-9]{1,3}$'
      and o <= 60
  ), '[]'::jsonb) end;
$function$;

-- Historie verzí: snímek kroku obsahuje i jeho suroviny.
create or replace function public.recipe_snapshot(p_recipe_id uuid)
returns jsonb
language sql
stable
set search_path to 'public'
as $function$
  select jsonb_build_object(
    'id', r.id,
    'owner_id', r.owner_id,
    'household_id', r.household_id,
    'visibility', r.visibility,
    'title', r.title,
    'description', r.description,
    'category', r.category,
    'servings', r.servings,
    'yield_unit', r.yield_unit,
    'alt_yield', r.alt_yield,
    'alt_yield_unit', r.alt_yield_unit,
    'prep_minutes', r.prep_minutes,
    'cook_minutes', r.cook_minutes,
    'rest_minutes', r.rest_minutes,
    'total_minutes', r.total_minutes,
    'temperatures', r.temperatures,
    'equipment', r.equipment,
    'tags', r.tags,
    'notes', r.notes,
    'rating', r.rating,
    'is_favorite', r.is_favorite,
    'photos', r.photos,
    'source_url', r.source_url,
    'current_version', r.current_version,
    'last_cooked_at', r.last_cooked_at,
    'created_at', r.created_at,
    'updated_at', r.updated_at,
    'deleted_at', r.deleted_at,
    'ingredients', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', i.id, 'name', i.name, 'quantity', i.quantity,
        'unit', i.unit, 'note', i.note
      ) order by i.position)
      from public.recipe_ingredients i where i.recipe_id = r.id
    ), '[]'::jsonb),
    'steps', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', s.id, 'instruction', s.instruction,
        'duration_minutes', s.duration_minutes, 'temperature_c', s.temperature_c,
        'kind', s.kind, 'parallel', s.parallel,
        'ingredient_refs', s.ingredient_refs
      ) order by s.position)
      from public.recipe_steps s where s.recipe_id = r.id
    ), '[]'::jsonb)
  )
  from public.recipes r
  where r.id = p_recipe_id;
$function$;


-- Ukládání z ChatGPT: kroky mohou nést „ingredient_refs“.
create or replace function public.api_save_recipe(
  p_recipe jsonb,
  p_recipe_id uuid default null,
  p_meta jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
set search_path to 'public'
as $function$
declare
  uid uuid := auth.uid();
  rid uuid;
  ver integer;
  v_title text := trim(coalesce(p_recipe->>'title', ''));
  v_servings numeric := coalesce(nullif(p_recipe->>'servings', '')::numeric, 4);
  v_yield text := case when lower(coalesce(p_recipe->>'yield_unit', '')) in ('ks', 'kus', 'kusy', 'kusů')
    then 'ks' else 'porce' end;
  v_alt numeric := nullif(p_recipe->>'alt_yield', '')::numeric;
  v_alt_unit text := case lower(trim(coalesce(p_recipe->>'alt_yield_unit', '')))
    when 'porce' then 'porce' when 'porcí' then 'porce'
    when 'ks' then 'ks' when 'kus' then 'ks' when 'kusy' then 'ks' when 'kusů' then 'ks'
    when 'l' then 'l' when 'litr' then 'l' when 'litry' then 'l' when 'litrů' then 'l'
    when 'ml' then 'ml'
    when 'g' then 'g' when 'gram' then 'g' when 'gramů' then 'g'
    when 'kg' then 'kg'
    else null end;
  v_prep integer := greatest(coalesce(nullif(p_recipe->>'prep_minutes', '')::numeric, 0), 0)::integer;
  v_cook integer := greatest(coalesce(nullif(p_recipe->>'cook_minutes', '')::numeric, 0), 0)::integer;
  v_rest integer := greatest(coalesce(nullif(p_recipe->>'rest_minutes', '')::numeric, 0), 0)::integer;
  v_temperatures jsonb := case when jsonb_typeof(p_recipe->'temperatures') = 'array'
    then p_recipe->'temperatures' else '[]'::jsonb end;
  v_equipment jsonb := case when jsonb_typeof(p_recipe->'equipment') = 'array'
    then p_recipe->'equipment' else '[]'::jsonb end;
  v_tags jsonb := coalesce((
    select jsonb_agg(t.tag order by t.ord)
    from (
      select distinct on (lower(trim(e.value))) left(trim(e.value), 40) as tag, e.ord
      from jsonb_array_elements_text(
        case when jsonb_typeof(p_recipe->'tags') = 'array' then p_recipe->'tags' else '[]'::jsonb end
      ) with ordinality as e(value, ord)
      where trim(e.value) <> ''
      order by lower(trim(e.value)), e.ord
      limit 30
    ) t
  ), '[]'::jsonb);
  v_rating numeric := nullif(p_meta->>'rating', '')::numeric;
  v_alt_given boolean := p_recipe ? 'alt_yield' or p_recipe ? 'alt_yield_unit';
  existing public.recipes;
begin
  if uid is null then
    raise exception 'Nepřihlášený uživatel.' using errcode = '42501';
  end if;
  if v_title = '' then
    raise exception 'Recept musí mít název.' using errcode = '22023';
  end if;
  if v_servings <= 0 then
    v_servings := 4;
  end if;
  if v_rating is not null and (v_rating < 0 or v_rating > 5) then
    v_rating := null;
  end if;
  -- Neúplná nebo stejná jednotka jako hlavní = bez druhé varianty.
  if v_alt is null or v_alt <= 0 or v_alt_unit is null or v_alt_unit = v_yield then
    v_alt := null;
    v_alt_unit := null;
  end if;

  if p_recipe_id is null then
    insert into public.recipes (
      owner_id, title, description, category, servings, yield_unit, alt_yield,
      alt_yield_unit, prep_minutes, cook_minutes, rest_minutes, total_minutes,
      temperatures, equipment, tags, notes, source_url, current_version
    ) values (
      uid, v_title, coalesce(p_recipe->>'description', ''),
      coalesce(p_recipe->>'category', ''), v_servings, v_yield, v_alt, v_alt_unit,
      v_prep, v_cook, v_rest, 0, v_temperatures, v_equipment, v_tags,
      coalesce(p_recipe->>'notes', ''), nullif(p_recipe->>'source_url', ''), 1
    )
    returning id into rid;
    ver := 1;
  else
    select * into existing from public.recipes
    where id = p_recipe_id and deleted_at is null
    for update;
    if not found then
      raise exception 'Recept nenalezen.' using errcode = 'P0002';
    end if;
    rid := existing.id;
    ver := existing.current_version + 1;
    update public.recipes set
      title = v_title,
      description = coalesce(p_recipe->>'description', ''),
      category = coalesce(p_recipe->>'category', ''),
      servings = v_servings,
      yield_unit = case when p_recipe ? 'yield_unit' then v_yield else yield_unit end,
      alt_yield = case when v_alt_given then v_alt else alt_yield end,
      alt_yield_unit = case when v_alt_given then v_alt_unit else alt_yield_unit end,
      prep_minutes = v_prep,
      cook_minutes = v_cook,
      rest_minutes = case when p_recipe ? 'rest_minutes' then v_rest else rest_minutes end,
      total_minutes = 0,
      temperatures = v_temperatures,
      equipment = v_equipment,
      tags = case when p_recipe ? 'tags' then v_tags else tags end,
      notes = coalesce(p_recipe->>'notes', ''),
      source_url = case when p_recipe ? 'source_url'
        then nullif(p_recipe->>'source_url', '') else source_url end,
      current_version = ver,
      updated_at = now()
    where id = rid;
    -- Stejná jednotka jako nová hlavní → druhá varianta nedává smysl.
    update public.recipes set alt_yield = null, alt_yield_unit = null
    where id = rid and alt_yield_unit = yield_unit;
    delete from public.recipe_ingredients where recipe_id = rid;
    delete from public.recipe_steps where recipe_id = rid;
  end if;

  insert into public.recipe_ingredients (recipe_id, position, name, quantity, unit, note)
  select rid, (t.ord - 1)::integer, trim(t.item->>'name'),
         case when nullif(t.item->>'quantity', '')::numeric > 0
           then nullif(t.item->>'quantity', '')::numeric end,
         coalesce(t.item->>'unit', ''), coalesce(t.item->>'note', '')
  from jsonb_array_elements(
    case when jsonb_typeof(p_recipe->'ingredients') = 'array'
      then p_recipe->'ingredients' else '[]'::jsonb end
  ) with ordinality as t(item, ord)
  where trim(coalesce(t.item->>'name', '')) <> '';

  insert into public.recipe_steps (
    recipe_id, position, instruction, duration_minutes, temperature_c, kind, parallel,
    ingredient_refs
  )
  select rid, (t.ord - 1)::integer, trim(t.item->>'instruction'),
         case when nullif(t.item->>'duration_minutes', '')::numeric > 0
           then round(nullif(t.item->>'duration_minutes', '')::numeric)::integer end,
         nullif(t.item->>'temperature_c', '')::numeric,
         case when t.item->>'kind' in ('active', 'cook', 'passive')
           then t.item->>'kind' else '' end,
         coalesce(t.item->>'parallel', 'false') = 'true',
         public.clean_step_refs(t.item->'ingredient_refs')
  from jsonb_array_elements(
    case when jsonb_typeof(p_recipe->'steps') = 'array'
      then p_recipe->'steps' else '[]'::jsonb end
  ) with ordinality as t(item, ord)
  where trim(coalesce(t.item->>'instruction', '')) <> '';

  insert into public.recipe_versions (
    recipe_id, version_number, snapshot, change_summary, change_reason,
    result_note, rating
  ) values (
    rid, ver, public.recipe_snapshot(rid),
    coalesce(nullif(trim(p_meta->>'change_summary'), ''),
             case when ver = 1 then 'Původní postup' else 'Úprava přes ChatGPT' end),
    coalesce(p_meta->>'change_reason', ''),
    coalesce(p_meta->>'result_note', ''),
    v_rating
  );

  return jsonb_build_object('id', rid, 'version', ver);
end;
$function$;
