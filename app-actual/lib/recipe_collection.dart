part of 'main.dart';

const _moreRecipes = <Recipe>[
  Recipe(
    id: 'tostada-mediterranea',
    name: 'Tostada mediterránea de jamón y tomate',
    servings: 2,
    kind: MealKind.desayuno,
    minutes: 10,
    difficulty: 'Fácil',
    tags: ['Pérdida de peso', 'Alta proteína', 'Mediterránea'],
    ingredients: [
      Ingredient('Pan artesanal integral', 140, 250),
      Ingredient('Tomate maduro', 160, 18),
      Ingredient('Aceite de oliva virgen extra', 10, 884),
      Ingredient('Jamón serrano', 65, 260),
      Ingredient('Ajo', 3, 149),
      Ingredient('Sal', 1, 0),
    ],
    steps: '1. Tuesta dos rebanadas de pan hasta que queden doradas y crujientes.\n\n2. Frota un diente de ajo sobre el pan caliente.\n\n3. Ralla el tomate maduro y escurre el agua sobrante.\n\n4. Reparte el tomate rallado sobre las tostadas.\n\n5. Añade un chorrito de aceite y una pizca de sal.\n\n6. Coloca el jamón serrano encima y sirve.',
  ),
  Recipe(id: 'macarrones-fit', name: 'Macarrones integrales con pavo y parmesano', servings: 2, kind: MealKind.comida, minutes: 25, difficulty: 'Fácil', tags: ['Ganancia muscular', 'Pérdida de peso'], ingredients: [
    Ingredient('Macarrones integrales',160,350), Ingredient('Pavo picado',250,140), Ingredient('Tomate triturado',250,25), Ingredient('Aceite de oliva',10,884), Ingredient('Parmesano',20,400), Ingredient('Ajo',5,149), Ingredient('Orégano',1,265)
  ], steps: '1. Añade la pasta al agua hirviendo. Remueve y sigue el tiempo indicado en el paquete.\n\n2. Calienta el aceite en la sartén. Desmenuza el pavo y cocínalo por completo.\n\n3. Pica el ajo y saltéalo 30 segundos con el pavo. Incorpora el tomate y el orégano.\n\n4. Cocina a fuego suave 5 minutos. Remueve hasta que la salsa cubra el dorso de la cuchara.\n\n5. Prueba la pasta. Al quedar al dente, reserva una taza del agua y escurre los macarrones.\n\n6. Saltea la pasta con la salsa. Añade el agua a cucharadas hasta que quede jugosa.\n\n7. Divide en dos raciones iguales. Ralla el parmesano al final.'),
  Recipe(
    id: 'salmon-horno',
    name: 'Salmón al horno con patatas, espárragos y salsa de yogur',
    servings: 2,
    kind: MealKind.cena,
    minutes: 35,
    difficulty: 'Fácil',
    tags: ['Ganancia muscular'],
    ingredients: [
      Ingredient('Salmón', 300, 208),
      Ingredient('Patata', 300, 77),
      Ingredient('Espárragos', 200, 20),
      Ingredient('Yogur natural', 120, 61),
      Ingredient('Limón', 30, 29),
      Ingredient('Aceite de oliva', 15, 884),
      Ingredient('Eneldo', 3, 43),
    ],
    steps: 'Corta las patatas en rodajas finas, mézclalas con aceite y hornéalas 15 minutos a 200 °C. Añade los espárragos y los lomos de salmón, salpimenta y hornea hasta que el pescado esté cocinado. Mezcla yogur, limón y eneldo con un poco de agua. Sirve el salmón con las verduras y la salsa.',
  ),

  Recipe(
    id: 'arroz-curry',
    name: 'Arroz al curry con pollo y verduras',
    servings: 2,
    kind: MealKind.comida,
    minutes: 30,
    difficulty: 'Fácil',
    tags: ['Ganancia muscular'],
    ingredients: [
      Ingredient('Arroz', 150, 360),
      Ingredient('Pechuga de pollo', 250, 120),
      Ingredient('Cebolla', 80, 40),
      Ingredient('Pimiento', 120, 31),
      Ingredient('Yogur natural', 120, 61),
      Ingredient('Curry en polvo', 6, 325),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Cuece el arroz según el envase. Corta el pollo y las verduras. Dora el pollo hasta que esté bien cocinado y reserva. Saltea la cebolla y el pimiento, añade el curry y remueve unos segundos. Baja el fuego, incorpora el yogur y un poco de agua. Vuelve a añadir el pollo y sirve sobre el arroz.',
  ),

  Recipe(
    id: 'pure-mantequilla',

    name: 'Puré de patatas con mantequilla',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Patata', 500, 77),
      Ingredient('Mantequilla', 30, 717),
      Ingredient('Leche', 75, 61),
      Ingredient('Sal', 2, 0),
    ],
    steps: 'Pela las patatas y córtalas en dados iguales. Cubre con agua fría y sal. Cuece 15–20 minutos, hasta que el tenedor entre sin resistencia. Escurre y deja salir el vapor un minuto. Machaca en caliente con la mantequilla. Incorpora 60–90 ml de leche caliente poco a poco, mezclando a mano. Evita la batidora para que el puré quede cremoso.',
  ),
  Recipe(
    id: 'cocina-1',

    name: 'Arroz con champiñones',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Arroz', 160, 360),
      Ingredient('Champiñones', 250, 22),
      Ingredient('Cebolla', 80, 40),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Sofríe la cebolla y dora los champiñones laminados. Añade el arroz y agua caliente según el envase. Cocina hasta que esté tierno y deja reposar tapado tres minutos.',
  ),
  Recipe(
    id: 'cocina-2',

    name: 'Garbanzos con espinacas',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Garbanzos cocidos', 340, 164),
      Ingredient('Espinacas', 180, 23),
      Ingredient('Ajo', 6, 149),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Dora el ajo en láminas. Añade las espinacas y remueve hasta que pierdan volumen. Incorpora los garbanzos escurridos y un chorrito de agua. Cocina cinco minutos.',
  ),
  Recipe(
    id: 'cocina-3',

    name: 'Crema de calabaza y zanahoria',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Calabaza', 450, 26),
      Ingredient('Zanahoria', 130, 41),
      Ingredient('Puerro', 80, 61),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Pocha el puerro. Añade las verduras troceadas y cubre justo con agua. Cuece hasta que estén tiernas y tritura, reservando parte del líquido para ajustar la textura.',
  ),
  Recipe(
    id: 'cocina-4',

    name: 'Ensalada de lentejas y pepino',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Lentejas cocidas', 320, 116),
      Ingredient('Pepino', 120, 15),
      Ingredient('Tomate', 180, 18),
      Ingredient('Limón', 30, 29),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Enjuaga y escurre las lentejas. Corta el pepino y el tomate en dados pequeños. Mezcla y aliña con limón y aceite justo antes de servir.',
  ),
  Recipe(
    id: 'cocina-5',

    name: 'Patata asada con yogur y cebollino',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Patata', 500, 77),
      Ingredient('Yogur natural', 120, 61),
      Ingredient('Cebollino', 6, 30),
      Ingredient('Aceite de oliva', 8, 884),
    ],
    steps: 'Pincha las patatas y ásalas a 200 °C hasta que el centro esté tierno. Mezcla yogur y cebollino picado. Abre las patatas y sirve con la salsa y aceite.',
  ),
  Recipe(
    id: 'cocina-6',

    name: 'Tostadas de aguacate y tomate',
    servings: 2,
    kind: MealKind.desayuno,
    ingredients: [
      Ingredient('Pan integral', 120, 247),
      Ingredient('Aguacate', 120, 160),
      Ingredient('Tomate', 100, 18),
      Ingredient('Limón', 15, 29),
    ],
    steps: 'Tuesta el pan. Aplasta el aguacate con zumo de limón y repártelo sobre las tostadas. Termina con tomate en láminas.',
  ),
  Recipe(
    id: 'cocina-7',

    name: 'Porridge de manzana y canela',
    servings: 2,
    kind: MealKind.desayuno,
    ingredients: [
      Ingredient('Avena', 80, 389),
      Ingredient('Leche', 350, 61),
      Ingredient('Manzana', 180, 52),
      Ingredient('Canela', 2, 247),
    ],
    steps: 'Cuece la avena con la leche y media manzana rallada, removiendo hasta espesar. Sirve con el resto de la manzana en dados y canela.',
  ),
  Recipe(
    id: 'cocina-8',

    name: 'Tortitas de plátano y avena',
    servings: 2,
    kind: MealKind.desayuno,
    ingredients: [
      Ingredient('Plátano', 180, 89),
      Ingredient('Huevos', 100, 143),
      Ingredient('Avena', 65, 389),
      Ingredient('Aceite de oliva', 5, 884),
    ],
    steps: 'Machaca el plátano y mezcla con los huevos y la avena triturada. Forma tortitas pequeñas en una sartén engrasada. Voltea cuando cuajen los bordes y cocina por ambos lados.',
  ),
  Recipe(
    id: 'cocina-9',

    name: 'Yogur con pera y nueces',
    servings: 2,
    kind: MealKind.merienda,
    ingredients: [
      Ingredient('Yogur natural', 300, 61),
      Ingredient('Pera', 180, 57),
      Ingredient('Nueces', 30, 654),
    ],
    steps: 'Reparte el yogur en dos cuencos. Corta la pera en cubos y rompe las nueces con las manos. Añade ambos al servir para conservar el crujiente.',
  ),
  Recipe(
    id: 'cocina-10',

    name: 'Hummus de pimiento asado',
    servings: 2,
    kind: MealKind.merienda,
    ingredients: [
      Ingredient('Garbanzos cocidos', 250, 164),
      Ingredient('Pimiento asado', 120, 31),
      Ingredient('Tahini', 20, 595),
      Ingredient('Limón', 25, 29),
    ],
    steps: 'Tritura los garbanzos escurridos con el pimiento, el tahini y el limón. Añade agua fría a cucharadas hasta que se pueda untar.',
  ),
  Recipe(
    id: 'cocina-11',

    name: 'Cuscús con calabacín y almendras',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Cuscús', 150, 376),
      Ingredient('Calabacín', 220, 17),
      Ingredient('Almendras', 25, 579),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Hidrata el cuscús según el envase y suéltalo con un tenedor. Dora el calabacín en dados y tuesta las almendras. Mezcla todo en caliente.',
  ),
  Recipe(
    id: 'cocina-12',

    name: 'Merluza en papillote',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Merluza', 350, 86),
      Ingredient('Puerro', 100, 61),
      Ingredient('Calabacín', 180, 17),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Corta las verduras en tiras finas. Reparte en dos hojas de papel de horno y coloca la merluza encima con aceite. Cierra los paquetes y hornea a 190 °C hasta que el pescado esté cocinado.',
  ),
  Recipe(
    id: 'cocina-13',

    name: 'Pasta con brócoli y limón',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Pasta integral', 160, 350),
      Ingredient('Brócoli', 250, 34),
      Ingredient('Limón', 25, 29),
      Ingredient('Parmesano', 30, 431),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Cuece la pasta y añade el brócoli los últimos minutos. Reserva un poco del agua. Mezcla todo con aceite, ralladura de limón y parmesano, aligerando con el agua reservada.',
  ),
  Recipe(
    id: 'cocina-14',

    name: 'Alubias con tomate y pimentón',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Alubias cocidas', 350, 127),
      Ingredient('Tomate triturado', 240, 32),
      Ingredient('Cebolla', 80, 40),
      Ingredient('Pimentón', 3, 282),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Pocha la cebolla; aparta del fuego y añade el pimentón. Incorpora el tomate y cocina diez minutos. Añade las alubias y calienta cinco minutos más.',
  ),
  Recipe(
    id: 'cocina-15',

    name: 'Revuelto de setas',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Huevos', 200, 143),
      Ingredient('Setas', 220, 22),
      Ingredient('Ajo', 5, 149),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Saltea las setas con ajo hasta evaporar su agua. Baja el fuego, añade los huevos batidos y remueve suavemente hasta que cuajen.',
  ),
  Recipe(
    id: 'cocina-16',

    name: 'Tofu dorado con sésamo',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Tofu', 300, 120),
      Ingredient('Zanahoria', 150, 41),
      Ingredient('Salsa de soja', 16, 53),
      Ingredient('Sésamo', 12, 573),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Seca el tofu y córtalo en cubos. Dóralo antes de añadir la zanahoria en tiras. Incorpora la salsa de soja con un poco de agua y termina con sésamo.',
  ),
  Recipe(
    id: 'cocina-17',

    name: 'Ensalada de quinoa y mango',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Quinoa', 140, 368),
      Ingredient('Mango', 180, 60),
      Ingredient('Pepino', 140, 15),
      Ingredient('Limón', 25, 29),
      Ingredient('Aceite de oliva', 10, 884),
    ],
    steps: 'Lava la quinoa y cuécela según el envase. Déjala templar. Mezcla con dados de mango y pepino y aliña con limón y aceite.',
  ),
  Recipe(
    id: 'cocina-18',

    name: 'Boniato con garbanzos al comino',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Boniato', 400, 86),
      Ingredient('Garbanzos cocidos', 240, 164),
      Ingredient('Comino', 3, 375),
      Ingredient('Aceite de oliva', 15, 884),
    ],
    steps: 'Corta el boniato en dados. Mezcla con aceite y comino y asa a 200 °C. A mitad de cocción incorpora los garbanzos secos por fuera. Retira cuando el boniato esté tierno.',
  ),
  Recipe(
    id: 'cocina-19',

    name: 'Batido de fresa y kéfir',
    servings: 2,
    kind: MealKind.merienda,
    ingredients: [
      Ingredient('Fresas', 220, 32),
      Ingredient('Kéfir', 300, 60),
      Ingredient('Plátano', 100, 89),
    ],
    steps: 'Lava las fresas y quita las hojas. Tritura con el kéfir frío y el plátano. Sirve enseguida.',
  ),
  Recipe(
    id: 'cocina-20',

    name: 'Tostada de ricotta y melocotón',
    servings: 2,
    kind: MealKind.desayuno,
    ingredients: [
      Ingredient('Pan integral', 120, 247),
      Ingredient('Ricotta', 100, 174),
      Ingredient('Melocotón', 180, 39),
    ],
    steps: 'Tuesta el pan, unta la ricotta y reparte el melocotón en láminas finas. Sirve mientras el pan sigue crujiente.',
  ),
  Recipe(
    id: 'cocina-21',

    name: 'Ensalada de tomate y mozzarella',
    servings: 2,
    kind: MealKind.cena,
    ingredients: [
      Ingredient('Tomate', 350, 18),
      Ingredient('Mozzarella', 160, 250),
      Ingredient('Albahaca', 6, 23),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Corta el tomate y la mozzarella en rodajas. Alterna en un plato, añade hojas de albahaca y termina con aceite de oliva.',
  ),
  Recipe(
    id: 'cocina-22',

    name: 'Arroz salteado con guisantes',
    servings: 2,
    kind: MealKind.comida,
    ingredients: [
      Ingredient('Arroz', 140, 360),
      Ingredient('Guisantes', 150, 81),
      Ingredient('Huevos', 100, 143),
      Ingredient('Zanahoria', 90, 41),
      Ingredient('Aceite de oliva', 12, 884),
    ],
    steps: 'Cuece y escurre el arroz. Saltea la zanahoria y los guisantes hasta que estén tiernos. Añade el huevo y remueve hasta cuajar. Incorpora el arroz y saltea dos minutos.',
  ),
  Recipe(
    id: 'cocina-23',

    name: 'Manzana asada con avena',
    servings: 2,
    kind: MealKind.merienda,
    ingredients: [
      Ingredient('Manzana', 350, 52),
      Ingredient('Avena', 45, 389),
      Ingredient('Mantequilla', 18, 717),
      Ingredient('Canela', 2, 247),
    ],
    steps: 'Corta las manzanas por la mitad y retira el corazón. Rellena con avena mezclada con mantequilla y canela. Hornea a 180 °C hasta que la pulpa esté tierna y la superficie dorada.',
  ),
];


