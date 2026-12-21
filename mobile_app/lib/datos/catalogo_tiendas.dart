import 'modelos/pedido.dart';

/// Negocios de ejemplo con pedido en línea. Cuando la app se conecte a
/// qboard.mx, su catálogo real reemplaza a este.
const tiendasDeEjemplo = [
  Tienda(
    id: 't-pizza',
    nombre: 'Pizzería La Plaza',
    giro: 'Pizzas',
    color: 0xFFD8563B,
    direccion: 'Portal Hidalgo 4, Centro',
    telefono: '3461234501',
    minutos: 40,
    envio: 25,
    minimo: 120,
    calificacion: 4.8,
    menu: [
      Producto(
        id: 'pz1',
        nombre: 'Pepperoni',
        mxn: 159,
        seccion: 'Pizzas',
        descripcion: 'Doble pepperoni y mozzarella.',
        grupos: [_tamano, _orilla],
      ),
      Producto(
        id: 'pz2',
        nombre: 'Hawaiana',
        mxn: 169,
        seccion: 'Pizzas',
        descripcion: 'Jamón, piña y mozzarella.',
        grupos: [_tamano, _orilla],
      ),
      Producto(
        id: 'pz3',
        nombre: 'Mexicana',
        mxn: 179,
        seccion: 'Pizzas',
        descripcion: 'Chorizo, jalapeño, cebolla y frijol.',
        grupos: [_tamano, _orilla],
      ),
      Producto(
        id: 'pz4',
        nombre: 'Cuatro quesos',
        mxn: 189,
        seccion: 'Pizzas',
        descripcion: 'Mozzarella, manchego, parmesano y queso de cabra.',
        grupos: [_tamano, _orilla],
        disponible: false,
      ),
      Producto(
        id: 'pz5',
        nombre: 'Alitas (10)',
        mxn: 149,
        seccion: 'Para acompañar',
        grupos: [
          GrupoOpciones('Salsa', [
            Opcion('BBQ'),
            Opcion('Búfalo'),
            Opcion('Mango habanero'),
          ]),
        ],
      ),
      Producto(
        id: 'pz6',
        nombre: 'Papas a la francesa',
        mxn: 59,
        seccion: 'Para acompañar',
      ),
      Producto(
        id: 'pz7',
        nombre: 'Refresco 2 L',
        mxn: 45,
        seccion: 'Bebidas',
        grupos: [
          GrupoOpciones('Sabor', [
            Opcion('Coca-Cola'),
            Opcion('Manzana'),
            Opcion('Naranja'),
          ]),
        ],
      ),
      Producto(
        id: 'pz8',
        nombre: 'Agua fresca',
        mxn: 22,
        descripcion: 'Hecha en la casa, del día.',
        seccion: 'Bebidas',
        grupos: [_saborAgua, _tamanoAgua],
      ),
    ],
  ),
  Tienda(
    id: 't-tacos',
    nombre: 'Tacos El Portal',
    giro: 'Tacos',
    color: 0xFFB5482B,
    direccion: 'Morelos 8, El Tanque',
    telefono: '3461234502',
    minutos: 25,
    envio: 20,
    calificacion: 4.9,
    menu: [
      Producto(
        id: 'tc1',
        nombre: 'Orden de pastor (5)',
        mxn: 75,
        seccion: 'Tacos',
        descripcion: 'Con piña, cebolla y cilantro.',
        grupos: [_tortilla],
      ),
      Producto(
        id: 'tc2',
        nombre: 'Orden de asada (5)',
        mxn: 85,
        seccion: 'Tacos',
        grupos: [_tortilla],
      ),
      Producto(
        id: 'tc3',
        nombre: 'Birria con consomé',
        mxn: 95,
        seccion: 'Tacos',
        descripcion: '4 tacos dorados y su consomé.',
      ),
      Producto(
        id: 'tc4',
        nombre: 'Quesabirria (3)',
        mxn: 110,
        seccion: 'Tacos',
      ),
      Producto(
        id: 'tc5',
        nombre: 'Agua fresca',
        mxn: 20,
        descripcion: 'Hecha en la casa, del día.',
        seccion: 'Bebidas',
        grupos: [_saborAgua, _tamanoAgua],
      ),
    ],
  ),
  Tienda(
    id: 't-cafe',
    nombre: 'Café Jardín',
    giro: 'Café y pan',
    color: 0xFF7A5A43,
    direccion: 'Frente al jardín principal',
    telefono: '3461234503',
    minutos: 20,
    envio: 15,
    calificacion: 4.7,
    menu: [
      Producto(
        id: 'cf1',
        nombre: 'Americano',
        mxn: 35,
        seccion: 'Café',
        grupos: [_tamanoCafe],
      ),
      Producto(
        id: 'cf2',
        nombre: 'Capuchino',
        mxn: 50,
        seccion: 'Café',
        grupos: [
          _tamanoCafe,
          GrupoOpciones('Leche', [
            Opcion('Entera'),
            Opcion('Deslactosada'),
            Opcion('Almendra', 10),
          ]),
        ],
      ),
      Producto(id: 'cf3', nombre: 'Frappé de moka', mxn: 65, seccion: 'Café'),
      Producto(
        id: 'cf4',
        nombre: 'Pan dulce',
        mxn: 18,
        seccion: 'Pan',
        grupos: [
          GrupoOpciones('Pieza', [
            Opcion('Concha'),
            Opcion('Cuerno'),
            Opcion('Oreja'),
          ]),
        ],
      ),
      Producto(
        id: 'cf5',
        nombre: 'Pastel de elote (rebanada)',
        mxn: 45,
        seccion: 'Pan',
      ),
    ],
  ),
  Tienda(
    id: 't-abarrotes',
    nombre: 'Abarrotes Don Chuy',
    giro: 'Tiendita',
    color: 0xFF5E9A55,
    direccion: 'Juárez 30, San Miguel Norte',
    telefono: '3461234504',
    minutos: 30,
    envio: 20,
    minimo: 100,
    calificacion: 4.6,
    menu: [
      Producto(id: 'ab1', nombre: 'Leche 1 L', mxn: 28, seccion: 'Básicos'),
      Producto(id: 'ab2', nombre: 'Huevo (18)', mxn: 62, seccion: 'Básicos'),
      Producto(
        id: 'ab3',
        nombre: 'Tortillas 1 kg',
        mxn: 24,
        seccion: 'Básicos',
      ),
      Producto(id: 'ab4', nombre: 'Pan de caja', mxn: 52, seccion: 'Básicos'),
      Producto(
        id: 'ab5',
        nombre: 'Garrafón 20 L',
        mxn: 45,
        seccion: 'Agua y refrescos',
        disponible: false,
      ),
      Producto(
        id: 'ab6',
        nombre: 'Refresco 600 ml',
        mxn: 22,
        seccion: 'Agua y refrescos',
      ),
    ],
  ),
];

const _tamano = GrupoOpciones('Tamaño', [
  Opcion('Mediana'),
  Opcion('Grande', 60),
  Opcion('Familiar', 110),
]);

const _orilla = GrupoOpciones('Orilla', [
  Opcion('Normal'),
  Opcion('Rellena de queso', 35),
]);

const _tortilla = GrupoOpciones('Tortilla', [
  Opcion('Maíz'),
  Opcion('Harina', 10),
]);

const _saborAgua = GrupoOpciones('Sabor', [
  Opcion('Jamaica'),
  Opcion('Horchata'),
  Opcion('Limón con chía'),
]);

const _tamanoAgua = GrupoOpciones('Tamaño', [
  Opcion('Medio litro'),
  Opcion('1 litro', 10),
  Opcion('Litro y medio', 20),
]);

const _tamanoCafe = GrupoOpciones('Tamaño', [
  Opcion('Chico'),
  Opcion('Grande', 10),
]);
