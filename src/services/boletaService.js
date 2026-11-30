import { VENTAS_URL, solicitud } from "./http";

export const TARJETA_APROBADA = "4111111111111111";
export const TARJETA_RECHAZADA = "4000000000000002";

export const ESTADOS_BOLETA = ["Pagada", "Enviada", "Entregada", "Rechazada", "Anulada"];
export const SIGUIENTES_ESTADOS = {
  Pagada: ["Enviada", "Anulada"],
  Enviada: ["Entregada", "Anulada"]
};


export const crearBoleta = ({ cliente, envio, items, numeroTarjeta }) =>
  solicitud(VENTAS_URL, "/boletas", {
    method: "POST",
    body: {
      cliente,
      envio,
      items: items.map((item) => ({ codigo: item.codigo, cantidad: item.cantidad })),
      numeroTarjeta
    }
  });

export const listarBoletas = (correo) =>
  solicitud(VENTAS_URL, correo ? `/boletas?correo=${encodeURIComponent(correo)}` : "/boletas");

export const listarMisBoletas = () => solicitud(VENTAS_URL, "/boletas/mias");

export const obtenerBoleta = (numero) => solicitud(VENTAS_URL, `/boletas/${encodeURIComponent(numero)}`);

export const cambiarEstadoBoleta = (numero, estado) =>
  solicitud(VENTAS_URL, `/boletas/${encodeURIComponent(numero)}/estado`, { method: "PUT", body: { estado } });

export const eliminarBoleta = (numero) =>
  solicitud(VENTAS_URL, `/boletas/${encodeURIComponent(numero)}`, { method: "DELETE" });