-- =====================================================================
--  Casey Cake Studio · Datos iniciales (los mismos que tiene index.html)
--  Ejecútalo después de schema.sql. Se puede volver a ejecutar sin duplicar.
-- =====================================================================

insert into settings (key, value) values
  ('deposit_pct',        '40'),
  ('deposit_over',       '3000'),
  ('flavor_surcharges',  '{"Sabor especial (+L. 100)": 100}'),
  ('business',           '{"name":"Casey Cake Studio","phone":"+504 8892-0885","whatsapp":"50488920885","address":"Colonia Los Maestros · La Ceiba, Atlántida","pickup":"Colonia Los Maestros, La Ceiba"}')
on conflict (key) do update set value = excluded.value;

insert into delivery_zones (id, name, cost) values
  (0, 'Centro y colonias céntricas', 60),
  (1, 'Colonias intermedias',        80),
  (2, 'Periferia de La Ceiba',       120)
on conflict (id) do update set name = excluded.name, cost = excluded.cost;

insert into coupons (code, type, value, min_total, title, label, when_txt, valid_from, valid_to) values
  ('GRACIAS10',    'pct',   10,  0,    'Thanksgiving', '10% de descuento (Thanksgiving)', '23 – 26 nov', '2026-11-23', '2026-11-26'),
  ('BLACKCASEY15', 'pct',   15,  800,  'Black Friday', '15% de descuento (Black Friday)', '27 – 30 nov', '2026-11-27', '2026-11-30'),
  ('ENVIOGRATIS',  'ship',  0,   1000, 'Cyber Monday', 'Delivery gratis (Cyber Monday)',  '30 nov',      '2026-11-30', '2026-11-30'),
  ('NAVIDADCASEY', 'fixed', 100, 1300, 'Navidad',      'L. 100 de descuento (Navidad)',   '1 – 24 dic',  '2026-12-01', '2026-12-24')
on conflict (code) do update set type = excluded.type, value = excluded.value, min_total = excluded.min_total,
  title = excluded.title, label = excluded.label, when_txt = excluded.when_txt,
  valid_from = excluded.valid_from, valid_to = excluded.valid_to;

-- Sabores y decoraciones que comparten los pasteles (SAB y DEC en index.html):
-- edítalos aquí o desde el panel de Supabase cuando quieras.
insert into products (id, name, categories, badge, price_txt, short_desc, stock, min_days, bundle_qty, bundle_price, flavors, decor, sort_order) values
  ('c8', 'Pastel de Boda (4 pisos)',  '{Pasteles}',                          'Bodas y eventos',    'L. 9,000+',           'Pastel elegante y personalizado, ideal para bodas y eventos de gran tamaño.', 2,  15, null, null, '{}', '{"Dorada elegante","Blanca con flores","Otra (descríbela en notas)"}', 1),
  ('c2', 'Pastel (10 a 20 personas)', '{Pasteles,"Especiales de Temporada"}', 'Más pedido',         'L. 1,380 – L. 1,480', 'Pastel personalizado con la temática y los colores de tu celebración.',       8,  4,  null, null, '{}', '{}', 2),
  ('c3', 'Pastel (30 personas)',      '{Pasteles,"Especiales de Temporada"}', 'Para la cena del 24', 'L. 1,500',           'Decorado a mano con rosas y frutos rojos, ideal para reuniones grandes.',     4,  4,  null, null, '{}', '{}', 3),
  ('c1', 'Pastel (4 a 8 personas)',   '{Pasteles}',                          'Ideal para regalar', 'L. 850 – L. 950',     'Pastel pequeño con decoración a tu gusto, ideal para cenas y regalos.',       10, 3,  null, null, '{}', '{}', 4),
  ('c4', 'Tres Leches',               '{Postres}',                           'Clásico',            'L. 700',              null,                                                                          12, 2,  null, null, '{}', '{}', 5),
  ('c5', 'Cupcakes (Promoción)',      '{Cupcakes,"Especiales de Temporada"}', 'Promoción Navideña', 'L. 200',              null,                                                                          20, 2,  2,    350,  '{Vainilla,Chocolate,Mixtos}', '{}', 6),
  ('c7', 'Brownies (6 unidades)',     '{Postres}',                           'Sello Casey',        'L. 200',              null,                                                                          20, 1,  null, null, '{}', '{}', 7),
  ('c6', 'Alfajores (6 unidades)',    '{Postres,"Especiales de Temporada"}', 'Para compartir',     'L. 150',              'Tradicionales alfajores rellenos, perfectos para regalar en esta temporada.', 20, 1,  null, null, '{}', '{}', 8)
on conflict (id) do update set name = excluded.name, categories = excluded.categories, badge = excluded.badge,
  price_txt = excluded.price_txt, short_desc = coalesce(excluded.short_desc, products.short_desc),
  min_days = excluded.min_days, bundle_qty = excluded.bundle_qty, bundle_price = excluded.bundle_price,
  flavors = excluded.flavors, decor = excluded.decor, sort_order = excluded.sort_order;

insert into product_presentations (product_id, position, label, price) values
  ('c8', 0, '4 pisos · diseño base', 9000),
  ('c2', 0, '10 personas', 1380),
  ('c2', 1, '15 personas', 1430),
  ('c2', 2, '20 personas', 1480),
  ('c3', 0, '30 personas', 1500),
  ('c1', 0, '4 a 8 personas', 850),
  ('c4', 0, 'Mediano', 700),
  ('c5', 0, 'Bandeja de 6', 200),
  ('c7', 0, 'Bandeja de 6', 200),
  ('c6', 0, 'Bandeja de 6', 150)
on conflict (product_id, position) do update set label = excluded.label, price = excluded.price;
