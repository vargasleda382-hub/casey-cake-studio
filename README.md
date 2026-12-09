# Casey Cake Studio · Catálogo Navideño 2026

Prototipo de tienda en línea para **Casey Cake Studio** (pastelería personalizada, La Ceiba, Atlántida).
Proyecto de Comercio Electrónico · CEUTEC · Sección 416 · Grupo 1 · Fase 2.

**Sitio publicado:** https://vargasleda382-hub.github.io/casey-cake-studio/

## Qué incluye
- Inicio en negro y dorado con el logo oficial y efecto de nieve
- Catálogo con 8 productos reales (pasteles, tres leches y bandejas), filtros, buscador y existencias simuladas
- Personalizar pedido (tamaño, sabor, decoración, mensaje y fecha) con resumen en tiempo real
- Carrito y pago: cupones, promo 2 bandejas de cupcakes por L. 350, delivery por zona o retiro en col. Los Maestros, pago por transferencia, efectivo o tarjeta simulada, anticipo del 40% solo desde L. 3,000 y comprobante con envío por WhatsApp
- Contacto con WhatsApp, punto de retiro, horario y formulario

- Panel administrativo de pedidos: estados, pagos, filtros y detalle de cada pedido

Los pagos y las existencias son simulados: no se realizan cobros reales.

## Archivos
| Archivo | Qué es |
|---|---|
| `index.html` | Tienda (estilos, íconos, imágenes y código incluidos en un solo archivo) |
| `admin.html` | Panel administrativo (también en `index.html#admin`): https://vargasleda382-hub.github.io/casey-cake-studio/admin.html |
| `database/schema.sql` | Estructura de la base de datos (PostgreSQL / Supabase) |
| `database/seed.sql` | Productos, cupones y zonas de entrega iniciales |

## Base de datos
Proyecto de [Supabase](https://supabase.com): `czsobthkekngcuckeyvj`.

Mientras `SB_KEY` esté vacía en `index.html` y `admin.html`, el sitio funciona como prototipo:
guarda los datos en el navegador (`localStorage`) y el panel usa el PIN de demostración.
Con la clave puesta, la tienda registra los pedidos en la base de datos y el panel pide
correo y contraseña.

1. En **SQL Editor**, ejecuta `database/schema.sql` y después `database/seed.sql`.
2. Copia la **publishable key** (o *anon key*) de **Project Settings → API Keys** en
   `const SB_KEY = '';` de `index.html` y de `admin.html`. Es pública por diseño; la que nunca
   debe ir en el sitio es la *secret / service_role key*.
3. En **Authentication → Users**, crea el usuario de la administradora (correo + contraseña).
4. En **Authentication → Sign In / Providers**, desactiva **Allow new users to sign up**:
   cualquier usuario con sesión tiene acceso total a los pedidos.

Tablas: `products`, `product_presentations`, `coupons`, `delivery_zones`, `settings`,
`orders`, `order_items`, `order_history`.

- Los visitantes solo pueden leer el catálogo y crear pedidos con la función `create_order`,
  que recalcula precios, cupón, envío y anticipo en el servidor y descuenta el stock.
- Solo un usuario con sesión iniciada (la administradora) puede ver y editar pedidos.
- El historial del pedido se registra solo al cambiar el estado o el pago.
- Los cupones solo valen dentro de sus fechas (`valid_from` – `valid_to`).

## Cupones de prueba
| Cupón | Beneficio | Compra mínima |
|---|---|---|
| GRACIAS10 | 10% (Thanksgiving, 23–26 nov) | — |
| BLACKCASEY15 | 15% (Black Friday, 27–30 nov) | L. 800 |
| ENVIOGRATIS | Delivery gratis (Cyber Monday, 30 nov) | L. 1,000 |
| NAVIDADCASEY | L. 100 (Navidad, 1–24 dic) | L. 1,300 |

Tarjeta de prueba: `4242 4242 4242 4242`, vencimiento `12/28`, CVV `123`.

## Cómo desplegar en GitHub Pages
1. Sube `index.html`, `admin.html`, `README.md` y `.nojekyll` a la raíz del repositorio `casey-cake-studio`.
2. Ve a **Settings → Pages**.
3. En **Build and deployment → Source** elige **Deploy from a branch**.
4. En **Branch** elige **main** y la carpeta **/ (root)**, y toca **Save**.
5. Espera 1–2 minutos y recarga: aparecerá el enlace del sitio.
