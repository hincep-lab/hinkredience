-- Jedna volitelná malá fotka výrobku přímo na nákupní položce.
-- Zůstává pod stávajícím RLS seznamu, nevytváří veřejnou URL.
alter table public.shopping_items
  add column if not exists photo_base64 text;

alter table public.shopping_items
  drop constraint if exists shopping_items_photo_check,
  add constraint shopping_items_photo_check check (
    photo_base64 is null or photo_base64 = '' or (
      length(photo_base64) <= 131072
      and photo_base64 ~ '^/9j/[A-Za-z0-9+/]*={0,2}$'
      and length(photo_base64) % 4 = 0
    )
  );
