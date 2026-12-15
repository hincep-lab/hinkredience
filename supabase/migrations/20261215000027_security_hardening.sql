-- Zpřísnění oprávnění podle bezpečnostní kontroly Supabase (15. 12. 2026).
-- NENÍ nasazeno na produkci: spouští se až po výslovném souhlasu.
-- Nemění data ani chování aplikace pro přihlášené uživatele.

-- 1) Pevná search_path u funkcí, které ji neměly nastavenou.
alter function public.touch_synced_at() set search_path = public;
alter function public.try_uuid(text) set search_path = public;
alter function public.protect_recipe_owner() set search_path = public;
alter function public.protect_shopping_list_owner() set search_path = public;
alter function public.price_store_ok(text) set search_path = public;

-- 2) Spouštěcí (trigger) funkce nikdo nevolá přímo přes API.
--    Triggery fungují dál – PostgreSQL při jejich spuštění EXECUTE nekontroluje.
revoke execute on function public.auto_share_recipe() from public, anon, authenticated;
revoke execute on function public.handle_new_household() from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.record_recipe_tombstone() from public, anon, authenticated;
revoke execute on function public.reject_purged_recipe() from public, anon, authenticated;

-- 3) Funkce pro přihlášené: nepřihlášený (anon) je volat nemá.
--    Pomocné funkce pro RLS potřebuje role authenticated.
revoke execute on function public.ai_register_usage(text) from public, anon;
revoke execute on function public.household_add_member(uuid, text) from public, anon;
revoke execute on function public.push_subscribe(text, text, text, text) from public, anon;
revoke execute on function public.can_access_recipe(uuid) from public, anon;
revoke execute on function public.can_access_shopping_list(uuid) from public, anon;
revoke execute on function public.is_household_member(uuid) from public, anon;
revoke execute on function public.is_household_owner(uuid) from public, anon;
revoke execute on function public.shares_household_with(uuid) from public, anon;

grant execute on function public.ai_register_usage(text) to authenticated;
grant execute on function public.household_add_member(uuid, text) to authenticated;
grant execute on function public.push_subscribe(text, text, text, text) to authenticated;
grant execute on function public.can_access_recipe(uuid) to authenticated;
grant execute on function public.can_access_shopping_list(uuid) to authenticated;
grant execute on function public.is_household_member(uuid) to authenticated;
grant execute on function public.is_household_owner(uuid) to authenticated;
grant execute on function public.shares_household_with(uuid) to authenticated;

-- current_sale_offers() zůstává veřejná záměrně: upozornění na akce
-- na pozadí v Androidu běží bez přihlášení (schváleno 18. 11. 2026).
