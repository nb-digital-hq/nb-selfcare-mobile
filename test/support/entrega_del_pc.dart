import 'dart:convert';

/// Una entrega de `POST /v1/acompanante` como la que arma el escritorio, con la forma
/// exacta que viaja (pasa por JSON, igual que en la red).
Map<String, Object?> entregaDelPc({
  bool comprado = false,
  String nombreArroz = 'Arroz integral',
  String rutina = 'Empuje',
}) {
  Map<String, Object?> producto(
    String clave,
    String nombre,
    String categoria,
    num gramos, {
    int? unidades,
    bool liquido = false,
    bool comprado = false,
  }) => <String, Object?>{
    'clave': clave,
    'nombre': <String, Object?>{'es': nombre, 'en': '$nombre (en)', 'pt': '$nombre (pt)'},
    'categoria': categoria,
    'gramos': gramos,
    'unidades': unidades,
    'liquido': liquido,
    'comprado': comprado,
  };
  final Map<String, Object?> json = <String, Object?>{
    'version': 1,
    'aplicadas': 0,
    'compras': <Object?>[
      <String, Object?>{
        'semana': '2026-10-26',
        'productos': <Object?>[
          producto('arroz', nombreArroz, 'cereales', 1200, comprado: comprado),
          producto('huevo', 'Huevos', 'proteinas', 300, unidades: 5),
          producto('leche', 'Leche', 'lacteos', 750, liquido: true),
          producto('raro', 'Algo nuevo', 'categoriaFutura', 80),
        ],
      },
      <String, Object?>{
        'semana': '2026-11-02',
        'productos': <Object?>[producto('pan', 'Pan', 'cereales', 400)],
      },
    ],
    'rutinas': <Object?>[
      <String, Object?>{
        'id': 'r1',
        'nombre': rutina,
        'bloques': <Object?>[
          <String, Object?>{
            'ejercicio': 'pushups',
            'dia': 1,
            'series': 2,
            'repeticiones': 10,
            'descansoS': 30,
          },
          <String, Object?>{
            'ejercicio': 'plank',
            'dia': 1,
            'series': 1,
            'repeticiones': 20,
            'descansoS': 30,
          },
          <String, Object?>{
            'ejercicio': 'pushups',
            'dia': 4,
            'series': 3,
            'repeticiones': 12,
            'descansoS': 60,
          },
        ],
      },
    ],
    'ejercicios': <String, Object?>{
      'pushups': <String, Object?>{
        'nombre': <String, Object?>{'es': 'Flexiones', 'en': 'Push-ups', 'pt': 'Flexões'},
        'porTiempo': false,
      },
      'plank': <String, Object?>{
        'nombre': <String, Object?>{'es': 'Plancha', 'en': 'Plank', 'pt': 'Prancha'},
        'porTiempo': true,
      },
    },
  };
  return jsonDecode(jsonEncode(json)) as Map<String, Object?>;
}
