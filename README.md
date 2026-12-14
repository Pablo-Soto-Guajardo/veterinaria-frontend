# Veterinaria San Marcos – Frontend (React)

Tienda online y panel de administración de la **Veterinaria San Marcos** (Rancagua), desarrollada para la
asignatura **Desarrollo FullStack II (DSY1104)** de Duoc UC – Evaluación Final Transversal.

El frontend se comunica por **API REST** con **tres microservicios** Spring Boot independientes. Cada uno
tiene su propio repositorio, su propio proceso y **su propia base de datos**:

| Repositorio | Responsabilidad | Puerto | Base de datos |
| --- | --- | --- | --- |
| Este repositorio (React) | Interfaz, sesión y rutas por rol | 5173 | — |
| `veterinaria-auth` | Usuarios, login, JWT y renovación de token | 8081 | `veterinaria_auth` |
| `veterinaria-catalogo` | Categorías, productos e inventario (stock) | 8082 | `veterinaria_catalogo` |
| `veterinaria-ventas` | Compras, boletas y estados de las órdenes | 8083 | `veterinaria_ventas` |

```
                ┌──▶ Auth      (firma el JWT)            ──▶ MySQL veterinaria_auth
React ──JWT─────┼──▶ Catálogo  (valida el JWT)           ──▶ MySQL veterinaria_catalogo
                └──▶ Ventas    (valida el JWT)           ──▶ MySQL veterinaria_ventas
                        │
                        └──REST + X-Api-Key──▶ Catálogo  (reserva / devuelve stock)
```

### Qué pasa si se cae un microservicio

Ningún servicio lee la base de datos de otro. Ventas guarda en cada boleta una copia (snapshot) del nombre,
precio y categoría de los productos, así que no necesita al Catálogo para mostrar compras ni reportes.

| Servicio caído | Sigue funcionando | Deja de funcionar |
| --- | --- | --- |
| Catálogo | Login, Mis compras, órdenes, reportes de ventas, usuarios | Ver productos y comprar (Ventas responde **503** sin cobrar ni guardar) |
| Ventas | Login, catálogo, detalle de productos, carrito, CRUD de productos y usuarios | Comprar y ver órdenes |
| Auth | Catálogo público y carrito; los tokens ya emitidos siguen siendo válidos | Iniciar sesión y administrar usuarios |

En el frontend cada sección carga sus datos por separado (`useCarga` por servicio): si un microservicio no
responde, solo esa tarjeta o tabla muestra "Servicio de X no disponible" y el resto del panel sigue en pie.

La versión de la Evaluación 1 (HTML, CSS y JavaScript) se conserva en el repositorio
[VeterinariaGrupo5](https://github.com/Pablo-Soto-Guajardo/VeterinariaGrupo5).

## Integrantes – Grupo 5

- Pablo Esteban Soto Guajardo
- Maximiliano Andrés Mondaca Grandón
- Pascal Ignacio Pacheco Bravo

## Tecnologías

| Herramienta | Uso |
| --- | --- |
| React 19 + Vite | Framework de interfaz y empaquetador |
| React Router | Navegación SPA, rutas dinámicas y rutas protegidas |
| React Bootstrap + Bootstrap 5 | Componentes y grilla responsiva |
| Bootstrap Icons | Íconos |
| Vitest + jsdom + React Testing Library + user-event | Pruebas unitarias y de componentes |
| @vitest/coverage-v8 | Informe de cobertura |
| fetch + Spring Boot | Comunicación REST con los backend (`src/services/`) |
| Nginx sobre AWS EC2 | Publicación del build de producción y proxy hacia los backend |

> **Sobre Jasmine y Karma:** la pauta menciona Jasmine y Karma. Según la Guía 13 del curso, la institución
> autorizó reemplazarlos por Vitest y React Testing Library, que se integran con Vite. Vitest usa la misma
> sintaxis (`describe`, `it`, `expect`) y agrega `vi.fn`, `vi.spyOn` y `vi.mock` para simular dependencias.

## Cómo ejecutar

Requiere **Node.js 18 o superior** (probado en Node 18, 20 y 22). Las versiones de Vite, Vitest y jsdom se
eligieron para que el proyecto funcione también en los computadores del laboratorio, que no siempre tienen
la última versión de Node.

1. Inicia los tres microservicios siguiendo sus README, en este orden: `veterinaria-auth` (8081),
   `veterinaria-catalogo` (8082) y `veterinaria-ventas` (8083). Auth, Catálogo y Ventas deben usar el mismo
   `JWT_SECRET`; Catálogo y Ventas, la misma `SERVICIO_API_KEY`.
2. Revisa `.env.development` (copia de `.env.example`): contiene las URL de las tres API
   (`VITE_AUTH_API_URL`, `VITE_CATALOGO_API_URL` y `VITE_VENTAS_API_URL`).
3. En este proyecto:

```bash
npm install
npm run dev          # servidor de desarrollo (http://localhost:5173)
npm run build        # build de producción en dist/
npm run preview      # revisa el build localmente
npm run lint         # análisis estático con oxlint
npm test             # pruebas en modo observación
npm run test:run     # ejecuta las pruebas una vez
npm run coverage     # pruebas + informe de cobertura (coverage/index.html)
```

### Cuentas y datos de demostración

| Rol | Correo | Contraseña |
| --- | --- | --- |
| Administrador | admin@duoc.cl | admin123 |
| Vendedor | vendedor@duoc.cl | vende123 |
| Cliente | cliente@gmail.com | cliente1 |

Las cuentas las crea el backend Auth al iniciar. Tarjetas de prueba en el checkout:
**4111 1111 1111 1111** (aprobada) y **4000 0000 0000 0002** (rechazada).

## Sesión y seguridad en el frontend

- `services/http.js` agrega `Authorization: Bearer <jwt>` a cada solicitud privada.
- El login guarda **token, refresh token y usuario en `sessionStorage`** (`utils/sesion.js`): la sesión
  sobrevive a la recarga de la página (F5) y se borra al cerrar la pestaña.
- Al recargar, `App` confirma la sesión con `GET /usuarios/me`. Si el JWT (15 min) venció, `http.js` lo
  **renueva** con `POST /auth/refresh` y repite la solicitud; si no se puede renovar, cierra la sesión.
- Cerrar sesión revoca el refresh token en el backend (`POST /auth/logout`).
- `utils/roles.js` define los **permisos por rol** y `components/layout/RutaProtegida.jsx` protege grupos de
  rutas (patrón `Navigate`/`Outlet` de la Guía 17). El menú del panel solo muestra lo que el rol puede usar.
- El frontend solo mejora la navegación: **el backend vuelve a validar el rol en cada solicitud**.

| Rol | Qué ve |
| --- | --- |
| Administrador | Tienda y panel completo: dashboard, órdenes (y cambio de estado), productos, categorías, usuarios, reportes y perfil |
| Vendedor | Solo **Productos** (lista y detalle) y **Órdenes** (lista y detalle), sin botones de crear, editar ni eliminar |
| Cliente | Solo la tienda: comprar y **Mis compras** |

## Mapa de rutas

### Tienda (públicas)

| URL | Vista |
| --- | --- |
| `/` | Home: carrusel, categorías, ofertas y destacados |
| `/productos` | Catálogo con búsqueda, filtro por categoría, solo con stock y orden |
| `/productos/:codigo` | Detalle de producto y productos relacionados |
| `/categorias` y `/categorias/:id` | Categorías y productos de una categoría |
| `/ofertas` | Productos con precio rebajado |
| `/nosotros` | Historia, misión, visión y equipo |
| `/blogs` y `/blogs/:id` | Noticias y detalle de cada artículo |
| `/contacto` | Formulario de contacto validado |
| `/registro` y `/login` | Registro de usuario e inicio de sesión |
| `/carrito` | Carrito con cantidades, total y productos sugeridos |
| `/checkout` | Datos del cliente, dirección de entrega y pago simulado |
| `/compra/exitosa/:numero` | Compra realizada y boleta (requiere sesión) |
| `/compra/error/:numero` | Pago rechazado con opción de reintentar (requiere sesión) |
| `/mis-compras` | Historial de boletas del cliente (requiere sesión) |
| `*` | Página 404 |

### Panel (Administrador; el Vendedor solo entra a productos y órdenes)

| URL | Vista |
| --- | --- |
| `/admin` | Dashboard con métricas y accesos |
| `/admin/ordenes` y `/admin/ordenes/:numero` | Órdenes y boleta |
| `/admin/productos` | Listado con búsqueda, ver, editar y eliminar |
| `/admin/productos/nuevo` | Nuevo producto |
| `/admin/productos/:codigo` y `/admin/productos/:codigo/editar` | Mostrar y editar producto |
| `/admin/productos/criticos` | Productos con stock crítico o agotado |
| `/admin/productos/reportes` | Inventario por categoría |
| `/admin/categorias`, `/nueva`, `/:id/editar` | Categorías |
| `/admin/usuarios`, `/nuevo`, `/:run`, `/:run/editar`, `/:run/compras` | Usuarios e historial de compras |
| `/admin/reportes` | Ventas totales, por categoría y productos más vendidos |
| `/admin/perfil` | Perfil del administrador |

## Estructura del proyecto

```
src/
├── App.jsx                 Estado global (carrito y sesión) y mapa de rutas
├── main.jsx                Monta App dentro de BrowserRouter
├── components/             Componentes reutilizables
│   ├── admin/              Formularios y piezas del panel
│   ├── compra/             Tabla de ítems y datos de la orden
│   ├── formularios/        FormularioUsuario y SelectorRegionComuna
│   ├── layout/             Encabezado, pie, layouts y RutaProtegida
│   └── productos/          TarjetaProducto, GrillaProductos, precio y stock
├── data/datosIniciales.js  Contenido fijo (blog, regiones, imágenes)
├── hooks/useCarga.js       Carga datos de la API con estados cargando/error
├── pages/
│   ├── tienda/             Vistas públicas
│   └── admin/              Vistas de administración
├── services/               Comunicación REST (fetch) con los backend
│   ├── http.js             Bearer, renovación del JWT y manejo de errores
│   ├── authService.js      Login, registro y cierre de sesión (Auth)
│   ├── usuarioService.js   CRUD de usuarios y perfil (Auth)
│   ├── categoriaService.js productoService.js  (Catálogo)
│   ├── boletaService.js    Compras y órdenes (Ventas)
├── utils/                  Sesión, roles, validaciones, carrito, precios, filtros y reportes
├── styles/tema.css         Identidad visual sobre Bootstrap
└── test/                   Configuración y ayudas de pruebas
```

Cada componente tiene una sola responsabilidad. Los datos llegan desde la API con `useEffect` (hook
`useCarga`), los formularios son **controlados** con `useState` y el estado compartido vive en `App`:
el carrito en `localStorage` y la sesión en `sessionStorage`.

Las reglas de negocio (stock, precios, códigos únicos, categorías en uso, etc.) ahora las aplica el
**backend**; el frontend muestra el mensaje que devuelve la API (por ejemplo, un `409`).

## Diseño responsivo

Se usa la grilla de React Bootstrap (`Container`, `Row`, `Col`). El catálogo muestra 1 columna en móvil, 2 desde
576 px, 3 desde 992 px y 4 desde 1200 px. El menú se contrae en un botón "Menú" bajo 992 px y el panel de
administración pasa de barra lateral a menú superior.

Revisión realizada en 375, 768, 1024 y 1440 px sobre las 37 rutas: sin desplazamiento horizontal, una sola
`h1` por página, foco visible, todas las imágenes con `alt` y todos los campos con su etiqueta.

## Pruebas y cobertura

**151 pruebas** en 28 archivos `.spec.js` / `.spec.jsx`, todas aprobadas.

| Métrica | Cobertura |
| --- | --- |
| Statements | 93,2 % |
| Branches | 88,4 % |
| Functions | 90,5 % |
| Lines | 94,0 % |

Las pruebas no necesitan los backend encendidos: `src/test/apiFalsa.js` reemplaza `fetch` (mock) por una API
en memoria que imita los tres microservicios, con JWT, refresh token y permisos por rol, y que permite
**apagar** un servicio. `Microservicios.spec.jsx` comprueba que con el Catálogo caído siguen funcionando el
dashboard, Mis compras y los reportes, y que con Ventas caído siguen funcionando el dashboard y el catálogo. Se prueban, entre otros:
el envío del header Bearer, la renovación automática del token (401 → refresh → reintento), la sesión que se
mantiene al recargar, el cierre de sesión al no poder renovar, el menú del Vendedor y los accesos restringidos.
`Checkout.spec.jsx` usa además `vi.mock` sobre `boletaService`.

## Despliegue en AWS EC2 (Guía 18)

Nginx actúa como **API Gateway**: el navegador solo ve el puerto 80 y Nginx reparte cada ruta a su
microservicio.

| Ruta pública | Destino | Acceso directo |
| --- | --- | --- |
| `/` | React (`/var/www/veterinaria-san-marcos`) | Público |
| `/api/auth-service/` | Auth 8081 | Solo 127.0.0.1 |
| `/api/catalogo-service/` | Catálogo 8082 (`/v1/inventario/` bloqueado desde afuera) | Solo 127.0.0.1 |
| `/api/ventas-service/` | Ventas 8083 | Solo 127.0.0.1 |
| `/docs/auth/`, `/docs/catalogo/`, `/docs/ventas/` | Swagger de cada microservicio | — |
| MySQL 8 | 3306, tres bases y tres usuarios | Solo local |

Los archivos de apoyo están en `deploy/`: `veterinaria-san-marcos.nginx.conf`, un `.service` por microservicio
y los ejemplos `auth.env.example`, `catalogo.env.example` y `ventas.env.example`. Usa **MySQL 8** (no MariaDB).

1. **EC2**: `sudo apt update && sudo apt install -y mysql-server openjdk-21-jre-headless nginx`
2. **Bases** (en `sudo mysql`): crear `veterinaria_auth`, `veterinaria_catalogo` y `veterinaria_ventas` con los
   usuarios `auth_app`, `catalogo_app` y `ventas_app`, cada uno con permisos solo sobre su base.
3. **JAR**: en cada backend `.\mvnw.cmd clean package` y dejarlos en `/opt/veterinaria-auth/app.jar`,
   `/opt/veterinaria-catalogo/app.jar` y `/opt/veterinaria-ventas/app.jar`.
4. **Variables**: crear `/etc/veterinaria/auth.env`, `catalogo.env` y `ventas.env` desde los ejemplos (mismo
   `JWT_SECRET` en los tres, misma `SERVICIO_API_KEY` en Catálogo y Ventas), `sudo chmod 600 /etc/veterinaria/*.env`.
5. **systemd**: copiar los tres `.service` a `/etc/systemd/system/` y ejecutar
   `sudo systemctl daemon-reload && sudo systemctl enable --now veterinaria-auth veterinaria-catalogo veterinaria-ventas`.
6. **React**: `npm run build` (usa `.env.production`), copiar `dist/` a `/var/www/veterinaria-san-marcos`.
7. **Nginx**: copiar `deploy/veterinaria-san-marcos.nginx.conf` a `/etc/nginx/sites-available/`, enlazarlo
   en `sites-enabled`, `sudo nginx -t && sudo systemctl reload nginx`.
8. **Swagger**: `http://IP/docs/auth/swagger-ui/index.html`, `/docs/catalogo/...` y `/docs/ventas/...`.

**Demostrar la resiliencia:** `sudo systemctl stop veterinaria-catalogo` y recargar la tienda: Mis compras,
órdenes y reportes siguen funcionando, y comprar responde "El catálogo no está disponible". Luego
`sudo systemctl start veterinaria-catalogo`.

La regla `try_files $uri $uri/ /index.html` permite recargar rutas internas como `/productos/ME005`.

## Créditos de imágenes

Fotografías de [Unsplash](https://unsplash.com), las mismas usadas en la Evaluación 1. Si una imagen externa no
carga, se muestra la imagen local `public/img/sin-imagen.svg`.