-- Veřejné úložiště ilustrací vestavěných jídel (dish-art/<id>.jpg).
-- Čtení je veřejné (obrázky jídel, žádná osobní data). Zapisovat smí jen
-- serverová funkce recipe-covers se servisním klíčem: pro anon ani
-- authenticated tu nejsou žádná pravidla pro zápis.
-- Na produkci navíc file_size_limit 8 MB a jen image/jpeg a image/png
-- (testovací maketa storage.buckets tyto sloupce nemá).
insert into storage.buckets (id, name, public)
values ('dish-art', 'dish-art', true)
on conflict (id) do nothing;
