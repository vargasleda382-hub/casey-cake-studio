-- =====================================================================
--  Casey Cake Studio · Base de datos (PostgreSQL / Supabase)
--  Ejecuta este archivo primero y luego seed.sql, en el SQL Editor de Supabase.
-- =====================================================================

-- ---------- Catálogo ----------
create table if not exists products (
  id            text primary key,                 -- 'c1', 'c2', ... (igual que en index.html)
  name          text        not null,
  categories    text[]      not null default '{}', -- Pasteles, Cupcakes, Postres, Especiales de Temporada
  badge         text,
  price_txt     text,                              -- texto mostrado, p. ej. 'L. 850 – L. 950'
  short_desc    text,
  description   text,
  flavors       text[]      not null default '{}',
  decor         text[]      not null default '{}',
  stock         integer     not null default 0 check (stock >= 0),
  min_days      integer     not null default 2 check (min_days >= 0),  -- días mínimos de anticipación
  bundle_qty    integer     check (bundle_qty > 1),                    -- promoción "N por L. X"
  bundle_price  numeric(10,2) check (bundle_price >= 0),
  active        boolean     not null default true,
  sort_order    integer     not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table if not exists product_presentations (
  product_id  text    not null references products(id) on delete cascade,
  position    integer not null,                    -- índice "pres" que usa la tienda (0, 1, 2…)
  label       text    not null,                    -- '10 personas', 'Bandeja de 6'…
  price       numeric(10,2) not null check (price >= 0),
  primary key (product_id, position)
);

create table if not exists coupons (
  code        text primary key,
  type        text not null check (type in ('pct','fixed','ship')),
  value       numeric(10,2) not null default 0,
  min_total   numeric(10,2) not null default 0,
  title       text,
  label       text,
  when_txt    text,
  valid_from  date,
  valid_to    date,
  active      boolean not null default true
);

create table if not exists delivery_zones (
  id        integer primary key,                   -- índice "zone" que usa la tienda (0, 1, 2)
  name      text not null,
  cost      numeric(10,2) not null check (cost >= 0),
  active    boolean not null default true
);

-- Ajustes generales: anticipo, recargos por sabor, datos del negocio…
create table if not exists settings (
  key    text primary key,
  value  jsonb not null
);

-- ---------- Pedidos ----------
create table if not exists orders (
  id               text primary key,               -- 'CCS-1209-4821'
  created_at       timestamptz not null default now(),
  status           text not null default 'nuevo'
                   check (status in ('nuevo','confirmado','preparacion','listo','entregado','cancelado')),
  pay_method       text not null check (pay_method in ('card','transfer','cash')),
  pay_status       text not null default 'pendiente'
                   check (pay_status in ('pendiente','anticipo','pagado')),
  pay_details      jsonb,
  customer_name    text not null,
  customer_phone   text not null,
  delivery_method  text not null check (delivery_method in ('delivery','pickup')),
  zone_id          integer references delivery_zones(id),
  address          text,
  address_ref      text,
  coupon_code      text references coupons(code),
  subtotal_list    numeric(10,2) not null,          -- sin promociones
  promo            numeric(10,2) not null default 0, -- ahorro por promociones
  subtotal         numeric(10,2) not null,
  discount         numeric(10,2) not null default 0, -- cupón
  shipping         numeric(10,2) not null default 0,
  total            numeric(10,2) not null,
  deposit          numeric(10,2) not null default 0, -- anticipo requerido
  admin_notes      text
);
create index if not exists orders_created_idx on orders (created_at desc);
create index if not exists orders_status_idx  on orders (status);

create table if not exists order_items (
  id            bigint generated always as identity primary key,
  order_id      text    not null references orders(id) on delete cascade,
  product_id    text    not null references products(id),
  product_name  text    not null,                  -- copia, por si el producto cambia después
  presentation  text,
  is_custom     boolean not null default false,    -- viene del configurador "Personaliza tu pastel"
  flavor        text,
  decor         text,
  event         text,
  note          text,
  delivery_date date,
  qty           integer not null check (qty > 0),
  unit_price    numeric(10,2) not null,
  line_total    numeric(10,2) not null
);
create index if not exists order_items_order_idx on order_items (order_id);

create table if not exists order_history (
  id        bigint generated always as identity primary key,
  order_id  text not null references orders(id) on delete cascade,
  at        timestamptz not null default now(),
  event     text not null
);
create index if not exists order_history_order_idx on order_history (order_id, at);

-- ---------- updated_at automático ----------
create or replace function touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

drop trigger if exists products_touch on products;
create trigger products_touch before update on products
  for each row execute function touch_updated_at();

-- Historial automático cuando cambia el estado del pedido o del pago
create or replace function log_order_change() returns trigger language plpgsql as $$
begin
  -- Mismos textos que muestra el panel administrativo
  if new.status is distinct from old.status then
    insert into order_history(order_id, event) values (new.id,
      case new.status
        when 'cancelado'   then 'Pedido cancelado'
        when 'nuevo'       then 'Estado cambiado a «Nuevo»'
        when 'confirmado'  then 'Estado cambiado a «Confirmado»'
        when 'preparacion' then 'Estado cambiado a «En preparación»'
        when 'listo'       then 'Estado cambiado a «Realizado»'
        when 'entregado'   then 'Estado cambiado a «Entregado»'
      end);
  end if;
  if new.pay_status is distinct from old.pay_status then
    insert into order_history(order_id, event) values (new.id,
      case new.pay_status
        when 'pendiente' then 'Pago: pago pendiente'
        when 'anticipo'  then 'Pago: anticipo recibido'
        when 'pagado'    then 'Pago: pagado'
      end);
  end if;
  return new;
end $$;

drop trigger if exists orders_log on orders;
create trigger orders_log after update on orders
  for each row execute function log_order_change();

-- =====================================================================
--  create_order: la tienda llama a esta función para registrar un pedido.
--  El servidor recalcula precios, cupón, envío y anticipo, y descuenta
--  el stock, así nadie puede mandar un pedido con precios alterados.
--
--  Ejemplo de p_order:
--  { "name":"Ana", "phone":"9999-0000", "method":"delivery", "zone":0,
--    "address":"Col. X", "ref":"Portón café", "pay":"transfer", "coupon":"NAVIDADCASEY",
--    "payDet":{...},
--    "items":[{"pid":"c2","pres":1,"qty":1,"flavor":"Chocolate","decor":"...","event":"...",
--              "note":"...","date":"2026-12-20","custom":false}] }
-- =====================================================================
create or replace function create_order(p_order jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id        text;
  v_item      jsonb;
  v_prod      products%rowtype;
  v_price     numeric;
  v_extra     numeric;
  v_unit      numeric;
  v_qty       integer;
  v_line      numeric;
  v_sub       numeric := 0;
  v_list      numeric := 0;
  v_ship      numeric := 0;
  v_disc      numeric := 0;
  v_total     numeric;
  v_dep       numeric := 0;
  v_method    text := coalesce(p_order->>'method', 'delivery');
  v_zone      delivery_zones%rowtype;
  v_coupon    coupons%rowtype;
  v_surch     jsonb := coalesce((select value from settings where key = 'flavor_surcharges'), '{}');
  v_dep_pct   numeric := coalesce((select (value)::text::numeric from settings where key = 'deposit_pct'), 40);
  v_dep_over  numeric := coalesce((select (value)::text::numeric from settings where key = 'deposit_over'), 3000);
  v_lines     jsonb := '[]';
begin
  if coalesce(trim(p_order->>'name'), '') = '' or coalesce(trim(p_order->>'phone'), '') = '' then
    raise exception 'Faltan el nombre o el teléfono del cliente';
  end if;
  if jsonb_array_length(coalesce(p_order->'items', '[]')) = 0 then
    raise exception 'El pedido no tiene productos';
  end if;

  -- 1) Precios y stock (bloquea las filas de producto mientras tanto)
  for v_item in select * from jsonb_array_elements(p_order->'items') loop
    v_qty := (v_item->>'qty')::integer;
    if v_qty is null or v_qty < 1 then raise exception 'Cantidad inválida'; end if;

    select * into v_prod from products where id = v_item->>'pid' and active for update;
    if not found then raise exception 'Producto no disponible: %', v_item->>'pid'; end if;
    if v_prod.stock < v_qty then raise exception 'Sin stock suficiente de %', v_prod.name; end if;

    select price into v_price from product_presentations
      where product_id = v_prod.id and position = coalesce((v_item->>'pres')::integer, 0);
    if not found then raise exception 'Presentación inválida para %', v_prod.name; end if;

    v_extra := coalesce((v_surch->>(v_item->>'flavor'))::numeric, 0);
    v_unit  := v_price + v_extra;
    if v_prod.bundle_qty is not null and v_extra = 0 then
      v_line := floor(v_qty / v_prod.bundle_qty) * v_prod.bundle_price + (v_qty % v_prod.bundle_qty) * v_unit;
    else
      v_line := v_unit * v_qty;
    end if;

    v_sub  := v_sub + v_line;
    v_list := v_list + v_unit * v_qty;
    v_lines := v_lines || jsonb_build_object('item', v_item, 'name', v_prod.name, 'unit', v_unit, 'line', v_line,
      'pres', (select label from product_presentations where product_id = v_prod.id and position = coalesce((v_item->>'pres')::integer, 0)));

    update products set stock = stock - v_qty where id = v_prod.id;
  end loop;

  -- 2) Envío
  if v_method = 'delivery' then
    select * into v_zone from delivery_zones where id = coalesce((p_order->>'zone')::integer, 0) and active;
    if not found then raise exception 'Zona de entrega inválida'; end if;
    v_ship := v_zone.cost;
  elsif v_method <> 'pickup' then
    raise exception 'Método de entrega inválido';
  end if;

  -- 3) Cupón (si no aplica, simplemente se ignora)
  if coalesce(p_order->>'coupon', '') <> '' then
    select * into v_coupon from coupons
      where code = upper(p_order->>'coupon') and active
        and (valid_from is null or current_date >= valid_from)
        and (valid_to   is null or current_date <= valid_to);
    if found and v_sub >= v_coupon.min_total then
      if v_coupon.type = 'ship' then
        if v_method = 'delivery' then v_disc := v_ship; end if;
      elsif v_coupon.type = 'pct' then
        v_disc := round(v_sub * v_coupon.value / 100);
      else
        v_disc := least(v_coupon.value, v_sub);
      end if;
    end if;
    if v_disc = 0 then v_coupon := null; end if;
  end if;

  v_total := greatest(0, v_sub - v_disc + v_ship);
  if v_total >= v_dep_over then v_dep := round(v_total * v_dep_pct / 100); end if;

  -- 4) Guardar
  v_id := 'CCS-' || to_char(now() at time zone 'America/Tegucigalpa', 'MMDD') || '-' || (1000 + floor(random() * 9000))::int;
  while exists (select 1 from orders where id = v_id) loop
    v_id := 'CCS-' || to_char(now() at time zone 'America/Tegucigalpa', 'MMDD') || '-' || (1000 + floor(random() * 9000))::int;
  end loop;

  insert into orders (id, pay_method, pay_status, pay_details, customer_name, customer_phone,
                      delivery_method, zone_id, address, address_ref, coupon_code,
                      subtotal_list, promo, subtotal, discount, shipping, total, deposit)
  values (v_id, p_order->>'pay', case when p_order->>'pay' = 'card' then 'pagado' else 'pendiente' end,
          p_order->'payDet', trim(p_order->>'name'), trim(p_order->>'phone'),
          v_method, case when v_method = 'delivery' then v_zone.id end,
          p_order->>'address', p_order->>'ref', v_coupon.code,
          v_list, v_list - v_sub, v_sub, v_disc, v_ship, v_total, v_dep);

  insert into order_items (order_id, product_id, product_name, presentation, is_custom, flavor, decor,
                           event, note, delivery_date, qty, unit_price, line_total)
  select v_id, l->'item'->>'pid', l->>'name', l->>'pres', coalesce((l->'item'->>'custom')::boolean, false),
         nullif(l->'item'->>'flavor', ''), nullif(l->'item'->>'decor', ''), nullif(l->'item'->>'event', ''),
         nullif(l->'item'->>'note', ''), nullif(l->'item'->>'date', '')::date,
         (l->'item'->>'qty')::integer, (l->>'unit')::numeric, (l->>'line')::numeric
  from jsonb_array_elements(v_lines) l;

  insert into order_history (order_id, event) values (v_id, 'Pedido recibido desde la tienda en línea');
  if p_order->>'pay' = 'card' then
    insert into order_history (order_id, event) values (v_id, 'Pago con tarjeta aprobado por la pasarela');
  end if;

  return jsonb_build_object('id', v_id, 'list', v_list, 'promo', v_list - v_sub, 'sub', v_sub,
                            'disc', v_disc, 'ship', v_ship, 'total', v_total, 'dep', v_dep);
end $$;

-- =====================================================================
--  Seguridad (Row Level Security)
--  · Visitantes (anon): leen el catálogo y crean pedidos SOLO vía create_order.
--  · Administradora (usuario con sesión iniciada en Supabase Auth): todo.
-- =====================================================================
alter table products              enable row level security;
alter table product_presentations enable row level security;
alter table coupons               enable row level security;
alter table delivery_zones        enable row level security;
alter table settings              enable row level security;
alter table orders                enable row level security;
alter table order_items           enable row level security;
alter table order_history         enable row level security;

-- Lectura pública del catálogo
drop policy if exists "catalogo publico" on products;
create policy "catalogo publico" on products for select using (active);
drop policy if exists "presentaciones publicas" on product_presentations;
create policy "presentaciones publicas" on product_presentations for select using (true);
drop policy if exists "zonas publicas" on delivery_zones;
create policy "zonas publicas" on delivery_zones for select using (active);
drop policy if exists "ajustes publicos" on settings;
create policy "ajustes publicos" on settings for select using (true);
-- Los cupones NO son públicos: se validan dentro de create_order.

-- Acceso total para la administradora
do $$
declare t text;
begin
  foreach t in array array['products','product_presentations','coupons','delivery_zones',
                           'settings','orders','order_items','order_history'] loop
    execute format('drop policy if exists "admin total" on %I', t);
    execute format('create policy "admin total" on %I for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;

-- Permisos de tabla (los proyectos nuevos de Supabase no los dan automáticamente).
-- Visitantes: solo leen el catálogo. Pedidos y cupones quedan fuera de su alcance.
grant usage on schema public to anon, authenticated;
grant select on products, product_presentations, delivery_zones, settings to anon;
grant select, insert, update, delete on products, product_presentations, coupons, delivery_zones,
  settings, orders, order_items, order_history to authenticated;

revoke all on function create_order(jsonb) from public;
grant execute on function create_order(jsonb) to anon, authenticated;
