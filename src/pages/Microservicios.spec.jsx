import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import App from "../App";
import { apiFalsa, iniciarSesionComo } from "../test/sesiones";

function renderRuta(ruta, rol) {
  if (rol) iniciarSesionComo(rol);
  render(
    <MemoryRouter initialEntries={[ruta]}>
      <App />
    </MemoryRouter>
  );
}

describe("Microservicios independientes: si uno se cae, el resto sigue funcionando", () => {
  it("con Catálogo caído, el dashboard igual muestra ventas y usuarios", async () => {
    apiFalsa().apagar("catalogo");
    renderRuta("/admin", "ADMIN");
    expect(await screen.findByText("Total vendido: $50.480")).toBeInTheDocument();
    expect(await screen.findByText("Clientes registrados: 1")).toBeInTheDocument();
    expect(await screen.findByText("Servicio de catálogo no disponible")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "#3" })).toBeInTheDocument();
  });

  it("con Ventas caído, el dashboard igual muestra productos y usuarios", async () => {
    apiFalsa().apagar("ventas");
    renderRuta("/admin", "ADMIN");
    expect(await screen.findByText("Clientes registrados: 1")).toBeInTheDocument();
    expect(await screen.findByText(/Inventario actual: \d+ unidades/)).toBeInTheDocument();
    expect(await screen.findByText("Servicio de ventas no disponible")).toBeInTheDocument();
    expect((await screen.findAllByText(/No se pudo conectar con el servicio de ventas/)).length).toBeGreaterThan(0);
  });

  it("con Ventas caído, la tienda sigue mostrando el catálogo", async () => {
    apiFalsa().apagar("ventas");
    renderRuta("/productos");
    expect((await screen.findAllByText("Bravecto (Fluralaner)")).length).toBeGreaterThan(0);
  });

  it("con Catálogo caído, el cliente igual ve sus compras", async () => {
    apiFalsa().apagar("catalogo");
    renderRuta("/mis-compras", "CLIENTE");
    expect(await screen.findByRole("heading", { level: 1, name: "Mis compras" })).toBeInTheDocument();
    expect(await screen.findByRole("table")).toBeInTheDocument();
  });

  it("con Catálogo caído, los reportes de ventas se calculan igual", async () => {
    apiFalsa().apagar("catalogo");
    renderRuta("/admin/reportes", "ADMIN");
    expect(await screen.findByRole("heading", { level: 1, name: "Reportes" })).toBeInTheDocument();
    expect(screen.getAllByText("$50.480").length).toBeGreaterThan(0);
  });
});