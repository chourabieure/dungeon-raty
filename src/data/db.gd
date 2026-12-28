extends Node
## Toutes les données d'équilibrage. Aucun autre script ne doit contenir de chiffres de contenu.

## Métaux, par rareté croissante. `value` = valeur d'une unité de minerai.
const METALS := {
	"bronze": {"name": "Bronze", "tier": 1, "value": 9, "hp": 3, "color": Color(0.80, 0.45, 0.20), "melt": 0.50},
	"fer": {"name": "Fer", "tier": 2, "value": 22, "hp": 4, "color": Color(0.62, 0.66, 0.72), "melt": 0.60},
	"argent": {"name": "Argent", "tier": 3, "value": 52, "hp": 5, "color": Color(0.86, 0.92, 1.0), "melt": 0.55},
	"mithril": {"name": "Mithril", "tier": 4, "value": 120, "hp": 6, "color": Color(0.35, 0.85, 0.95), "melt": 0.72},
	"orichalque": {"name": "Orichalque", "tier": 5, "value": 280, "hp": 8, "color": Color(1.0, 0.42, 0.12), "melt": 0.82},
}
const METAL_ORDER := ["bronze", "fer", "argent", "mithril", "orichalque"]

## Ce qui se forge. `ore` = unités de minerai, `mult` = valeur ajoutée, `hits` = coups de marteau.
const RECIPES := {
	"marmite": {"name": "Marmite", "ore": 2, "mult": 1.7, "hits": 4, "tier": 1, "blurb": "Toute expédition commence par un ragoût."},
	"dague": {"name": "Dague", "ore": 2, "mult": 1.8, "hits": 4, "tier": 1, "blurb": "Petite, pointue, pratique."},
	"epee": {"name": "Épée", "ore": 3, "mult": 2.0, "hits": 6, "tier": 1, "blurb": "Le classique des aventuriers pressés de mourir."},
	"hache": {"name": "Hache", "ore": 4, "mult": 2.05, "hits": 6, "tier": 1, "blurb": "Pour les gens qui ne visent pas."},
	"bouclier": {"name": "Bouclier", "ore": 5, "mult": 2.15, "hits": 7, "tier": 2, "blurb": "Sert aussi de plat à gratin."},
	"casque": {"name": "Casque", "ore": 4, "mult": 2.2, "hits": 7, "tier": 2, "blurb": "Taille unique. Unique gobelin."},
}
const QUALITIES := [
	{"name": "Tordu", "mult": 0.55, "color": Color(0.62, 0.55, 0.50)},
	{"name": "Correct", "mult": 1.0, "color": Color(0.90, 0.88, 0.80)},
	{"name": "Beau", "mult": 1.3, "color": Color(0.55, 0.85, 0.45)},
	{"name": "Superbe", "mult": 1.7, "color": Color(0.45, 0.72, 1.0)},
	{"name": "Chef-d'œuvre", "mult": 2.4, "color": Color(1.0, 0.76, 0.25)},
]

## Provisions, butin et plats. heal/stamina à l'usage ; `buff` = [nom, secondes].
const ITEMS := {
	"ration": {"name": "Ration", "price": 12, "heal": 25, "blurb": "Pain dur, fromage plus dur.", "shop": true, "use": "eat"},
	"potion": {"name": "Potion douteuse", "price": 45, "heal": 70, "blurb": "Rouge. Tiède. Efficace.", "shop": true, "use": "eat"},
	"fagot": {"name": "Fagot de camp", "price": 18, "blurb": "Allume un feu de camp pour cuisiner et te reposer.", "shop": true, "use": ""},
	"corde": {"name": "Corde de rappel", "price": 35, "blurb": "Remonte à la forge avec tout ton butin.", "shop": true, "use": "recall"},
	"bombe": {"name": "Pétard gobelin", "price": 28, "blurb": "Creuse. Beaucoup. Recule.", "shop": true, "use": "bomb"},
	"viande_rat": {"name": "Cuisse de rat", "price": 4, "food": "viande", "blurb": "Maigre mais honnête."},
	"aile_chauve": {"name": "Aile de chauve-souris", "price": 5, "food": "viande", "blurb": "Croustille si on la grille."},
	"gelee": {"name": "Gelée de slime", "price": 6, "food": "liant", "blurb": "Rincer trois fois. Sécher. Prier."},
	"champignon": {"name": "Cèpe luisant", "price": 4, "food": "legume", "blurb": "Il brille. C'est normal, paraît-il."},
	"os": {"name": "Os à moelle", "price": 7, "food": "os", "blurb": "Le propriétaire n'en avait plus l'usage."},
	"chair_zombie": {"name": "Barbaque faisandée", "price": 2, "food": "louche", "blurb": "Affinée quarante ans en cave."},
	"brochette": {"name": "Brochettes de rat", "price": 14, "heal": 45, "blurb": "Un classique des tunnels.", "use": "eat"},
	"poelee": {"name": "Poêlée luisante", "price": 16, "heal": 30, "buff": ["lueur", 120.0], "blurb": "Tu éclaires de l'intérieur.", "use": "eat"},
	"aspic": {"name": "Aspic de slime", "price": 20, "heal": 35, "buff": ["rebond", 90.0], "blurb": "Tremblotant. Ça rend élastique.", "use": "eat"},
	"bouillon": {"name": "Bouillon d'os", "price": 26, "heal": 60, "buff": ["costaud", 120.0], "blurb": "Il a mijoté plus longtemps qu'il n'a vécu.", "use": "eat"},
	"ragout": {"name": "Ragoût du mineur", "price": 34, "heal": 100, "buff": ["vigueur", 150.0], "blurb": "Tout ce qui traînait, mais avec amour.", "use": "eat"},
	"infame": {"name": "Tambouille infâme", "price": 1, "heal": 12, "blurb": "Techniquement comestible.", "use": "eat"},
	"croute_sel": {"name": "Rôti en croûte de sel", "price": 38, "heal": 80, "buff": ["costaud", 180.0], "blurb": "On casse la croûte. Littéralement.", "use": "eat"},
	"truffade": {"name": "Truffade des profondeurs", "price": 52, "heal": 120, "buff": ["vigueur", 240.0], "blurb": "Même les nains se taisent en la mangeant.", "use": "eat"},
	"hydromel": {"name": "Hydromel de roche", "price": 44, "heal": 50, "buff": ["rebond", 200.0], "blurb": "Fait pétiller les genoux.", "use": "eat"},
	"sel": {"name": "Sel gemme", "price": 6, "food": "sel", "blurb": "Lécher la paroi avant de miner. Méthode officielle."},
	"truffe": {"name": "Truffe noire", "price": 14, "food": "legume", "blurb": "Le nez de Raty a enfin servi à quelque chose."},
	"miel": {"name": "Miel de roche", "price": 11, "food": "liant", "blurb": "Les abeilles d'en bas n'ont pas d'yeux. Elles ont autre chose."},
	# Matériaux de chantier. `mat` : 1 = brut, 2 = travaillé à un poste de l'atelier.
	"pierre": {"name": "Moellon", "price": 1, "mat": 1, "blurb": "Il y en a partout. C'est tout l'intérêt."},
	"bois": {"name": "Bois de mine", "price": 3, "mat": 1, "blurb": "Racines, souches et étais que plus personne ne réclame."},
	"argile": {"name": "Argile", "price": 3, "mat": 1, "blurb": "Colle aux mains, aux bottes, aux oreilles."},
	"charbon": {"name": "Charbon", "price": 4, "mat": 1, "blurb": "Noir dehors, noir dedans, rouge quand il faut."},
	"fibre": {"name": "Fibre de racine", "price": 3, "mat": 1, "blurb": "Ça se tresse, ça se tisse, ça gratte."},
	"quartz": {"name": "Quartz", "price": 7, "mat": 1, "blurb": "Du verre qui ne le sait pas encore."},
	"resine": {"name": "Résine ambrée", "price": 7, "mat": 1, "blurb": "Un moucheron de bonne humeur est pris dedans."},
	"grand_os": {"name": "Os de géant", "price": 12, "mat": 1, "blurb": "Fait de très belles poutres. Ne pas demander à qui."},
	"soufre": {"name": "Soufre", "price": 9, "mat": 1, "blurb": "Raty jure que ce n'est pas lui."},
	"cristal": {"name": "Éclat de cristal", "price": 16, "mat": 1, "blurb": "Garde un peu de lumière pour plus tard."},
	"obsidienne": {"name": "Obsidienne", "price": 24, "mat": 1, "blurb": "La montagne a eu très chaud, puis très froid."},
	"planche": {"name": "Planche", "price": 5, "mat": 2, "blurb": "Droite. Enfin, droite pour un gobelin."},
	"brique": {"name": "Brique", "price": 7, "mat": 2, "blurb": "De l'argile qui a pris une décision."},
	"dalle": {"name": "Dalle taillée", "price": 6, "mat": 2, "blurb": "Un moellon avec des manières."},
	"toile": {"name": "Toile", "price": 9, "mat": 2, "blurb": "Pour les tentes, les auvents et les moments d'émotion."},
	"verre": {"name": "Verre soufflé", "price": 18, "mat": 2, "blurb": "Presque transparent, presque sans bulles."},
	# Gemmes : se vendent mal seules, très bien serties. `gem` = multiplicateur du prix de l'objet.
	"rubis": {"name": "Rubis", "price": 30, "gem": 1.45, "color": Color(0.92, 0.20, 0.26), "blurb": "Rouge comme une joue de nain."},
	"saphir": {"name": "Saphir", "price": 24, "gem": 1.35, "color": Color(0.26, 0.46, 0.95), "blurb": "Un morceau du ciel, tombé très bas."},
	"emeraude": {"name": "Émeraude", "price": 18, "gem": 1.25, "color": Color(0.25, 0.78, 0.42), "blurb": "Assortie à la peau. Raty hésite à la vendre."},
	"diamant": {"name": "Diamant noir", "price": 70, "gem": 1.8, "color": Color(0.52, 0.42, 0.68), "blurb": "Il avale la lumière et réclame du rab."},
}
const QUICK := ["ration", "potion", "brochette", "poelee", "aspic", "bouillon", "ragout", "croute_sel", "truffade", "hydromel", "infame", "bombe", "corde"]
## Cuisine au camp : ingrédients nécessaires -> plat. Première recette qui correspond.
const COOKING := [
	{"needs": {"truffe": 1, "viande_rat": 1, "sel": 1}, "out": "truffade"},
	{"needs": {"viande_rat": 1, "sel": 2}, "out": "croute_sel"},
	{"needs": {"miel": 2, "champignon": 1}, "out": "hydromel"},
	{"needs": {"viande_rat": 1, "champignon": 1, "os": 1}, "out": "ragout"},
	{"needs": {"os": 2}, "out": "bouillon"},
	{"needs": {"gelee": 1, "champignon": 1}, "out": "aspic"},
	{"needs": {"viande_rat": 2}, "out": "brochette"},
	{"needs": {"aile_chauve": 1, "champignon": 1}, "out": "poelee"},
	{"needs": {"champignon": 2}, "out": "poelee"},
	{"needs": {"chair_zombie": 1}, "out": "infame"},
]
const BUFFS := {
	"lueur": "Lueur : tu vois plus loin",
	"rebond": "Rebond : double saut",
	"costaud": "Costaud : −35 % de dégâts",
	"vigueur": "Vigueur : endurance ×2",
}

## Bestiaire. `scene` optionnel : un script dédié dans src/mobs, sinon comportement `ai`.
const MOBS := {
	"rat": {"name": "Rat de cave", "ai": "ground", "hp": 14, "dmg": 7, "speed": 4.4, "reach": 1.1, "windup": 0.38, "radius": 0.30, "height": 0.5, "drop": {"viande_rat": 0.8}, "coins": 1, "note": "Toujours en bande. Cuisse à griller, queue à jeter."},
	"chauve_souris": {"name": "Chauve-souris", "ai": "flyer", "hp": 9, "dmg": 6, "speed": 5.2, "reach": 0.9, "windup": 0.30, "radius": 0.28, "height": 0.4, "drop": {"aile_chauve": 0.7}, "coins": 1, "note": "Fuit la lumière vive, sauf si elle a faim."},
	"slime": {"name": "Slime", "ai": "hopper", "hp": 26, "dmg": 9, "speed": 3.4, "reach": 1.0, "windup": 0.45, "radius": 0.40, "height": 0.7, "drop": {"gelee": 1.0}, "coins": 2, "note": "Un estomac qui a oublié d'avoir un corps autour."},
	"squelette": {"name": "Squelette", "ai": "ground", "hp": 38, "dmg": 15, "speed": 3.3, "reach": 1.7, "windup": 0.55, "radius": 0.32, "height": 1.6, "drop": {"os": 0.9}, "coins": 5, "note": "Pare-le : il se démonte. Bouillon conseillé."},
	"zombie": {"name": "Zombie mineur", "ai": "ground", "hp": 70, "dmg": 20, "speed": 1.9, "reach": 1.5, "windup": 0.75, "radius": 0.38, "height": 1.6, "drop": {"chair_zombie": 0.9}, "coins": 6, "note": "Creuse encore, par habitude. Ne pas manger. Sauf si."},
}

## Strates, de haut en bas.
const STRATA := [
	{"name": "Les Galeries humides", "sub": "Ça sent la cave. C'est la tienne.", "ores": {"bronze": 1.0, "fer": 0.12}, "mobs": {"rat": 1.0, "chauve_souris": 0.7}, "rooms": 9, "count": 13, "rock": "humide", "fog": Color(0.62, 0.62, 0.55), "ambient": Color(0.40, 0.37, 0.45), "glow": Color(0.72, 0.86, 0.66)},
	{"name": "La Champignonnière", "sub": "Tout ici pousse, même ce qui ne devrait pas.", "ores": {"bronze": 0.5, "fer": 1.0}, "mobs": {"slime": 1.0, "rat": 0.7, "chauve_souris": 0.5}, "rooms": 11, "count": 17, "rock": "mousse", "fog": Color(0.62, 0.66, 0.46), "ambient": Color(0.43, 0.44, 0.40), "glow": Color(0.90, 0.88, 0.48)},
	{"name": "L'Ossuaire", "sub": "Des mineurs. Beaucoup de mineurs.", "ores": {"fer": 0.6, "argent": 1.0}, "mobs": {"squelette": 1.0, "zombie": 0.35, "chauve_souris": 0.4}, "rooms": 12, "count": 19, "rock": "os", "fog": Color(0.72, 0.62, 0.48), "ambient": Color(0.43, 0.37, 0.38), "glow": Color(0.98, 0.82, 0.52)},
	{"name": "Le Lac de cristal", "sub": "Même la lumière a froid.", "ores": {"argent": 0.6, "mithril": 1.0}, "mobs": {"squelette": 0.8, "slime": 0.8, "zombie": 0.6}, "rooms": 13, "count": 22, "rock": "cristal", "fog": Color(0.60, 0.66, 0.78), "ambient": Color(0.36, 0.38, 0.50), "glow": Color(0.66, 0.82, 0.96)},
	{"name": "La Gueule de braise", "sub": "Quelque chose respire en dessous.", "ores": {"mithril": 0.6, "orichalque": 1.0}, "mobs": {"zombie": 1.0, "squelette": 1.0}, "rooms": 14, "count": 26, "rock": "braise", "fog": Color(0.74, 0.44, 0.32), "ambient": Color(0.44, 0.27, 0.29), "glow": Color(1.0, 0.52, 0.22)},
]
## Multiplicateur PV/dégâts des monstres par strate.
const DEPTH_HP := [1.0, 1.3, 1.6, 2.2, 3.0]
const DEPTH_DMG := [1.0, 1.2, 1.4, 1.8, 2.3]

## Améliorations : un niveau = un coût {or, minerai}. `values` indexé par niveau (0 = départ).
const UPGRADES := {
	"pioche": {"name": "Pioche", "blurb": "Mine des métaux plus durs, plus vite.", "values": [1, 2, 3, 4, 5], "costs": [{"or": 90, "bronze": 6}, {"or": 320, "fer": 8}, {"or": 950, "argent": 8}, {"or": 2600, "mithril": 8}]},
	"arme": {"name": "Arme", "blurb": "Des dégâts, tout simplement.", "values": [9, 15, 24, 38, 60], "costs": [{"or": 80, "bronze": 5}, {"or": 300, "fer": 7}, {"or": 900, "argent": 7}, {"or": 2400, "mithril": 7}]},
	"armure": {"name": "Tablier de cuir", "blurb": "+ points de vie maximum.", "values": [100, 125, 155, 190, 240], "costs": [{"or": 70}, {"or": 260, "fer": 4}, {"or": 800, "argent": 5}, {"or": 2200, "mithril": 5}]},
	"sac": {"name": "Sac à dos", "blurb": "+ place pour le minerai.", "values": [14, 22, 32, 45, 60], "costs": [{"or": 60}, {"or": 200, "fibre": 6}, {"or": 600, "toile": 6}, {"or": 1600, "toile": 12, "grand_os": 4}]},
	"lanterne": {"name": "Lanterne", "blurb": "Éclaire plus loin dans le noir.", "values": [9.0, 11.5, 14.0, 17.0], "costs": [{"or": 50}, {"or": 220, "resine": 5}, {"or": 700, "verre": 4, "cristal": 6}]},
	"bottes": {"name": "Bottes", "blurb": "+ endurance pour courir et esquiver.", "values": [100, 130, 165, 210], "costs": [{"or": 65}, {"or": 240, "fibre": 8}, {"or": 750, "toile": 6, "resine": 6}]},
}

## Gisements de la grotte, en plus des filons. `on` : sol, mur ou plafond. `hits` = coups de pioche (0 = à la main).
## `drop` = {id: [min, max]}. `strates` = nombre par strate. `r` = place à laisser libre autour.
const GISEMENTS := {
	"bloc": {"name": "Bloc fendu", "on": "sol", "hits": 3, "pick": 1, "drop": {"pierre": [4, 6]}, "strates": [4, 3, 3, 3, 3], "r": 0.7, "color": Color(0.66, 0.62, 0.57)},
	"souche": {"name": "Vieille souche", "on": "sol", "hits": 3, "pick": 1, "drop": {"bois": [3, 5]}, "strates": [5, 5, 2, 0, 0], "r": 0.8, "color": Color(0.62, 0.43, 0.27)},
	"champi_geant": {"name": "Champignon géant", "on": "sol", "hits": 4, "pick": 1, "drop": {"bois": [2, 4], "champignon": [1, 3]}, "strates": [1, 6, 1, 0, 0], "r": 0.9, "color": Color(0.90, 0.62, 0.48)},
	"argile_banc": {"name": "Banc d'argile", "on": "sol", "hits": 2, "pick": 1, "drop": {"argile": [3, 5]}, "strates": [4, 3, 1, 2, 0], "r": 0.7, "color": Color(0.80, 0.50, 0.36)},
	"racines": {"name": "Racines pendantes", "on": "plafond", "hits": 1, "pick": 1, "drop": {"fibre": [2, 4]}, "strates": [5, 5, 2, 1, 0], "r": 0.5, "color": Color(0.72, 0.56, 0.38)},
	"charbon_veine": {"name": "Veine de charbon", "on": "mur", "hits": 3, "pick": 1, "drop": {"charbon": [3, 5]}, "strates": [3, 3, 4, 2, 5], "r": 0.6, "color": Color(0.24, 0.22, 0.27)},
	"resine_noeud": {"name": "Nœud résineux", "on": "mur", "hits": 2, "pick": 1, "drop": {"resine": [2, 3]}, "strates": [1, 4, 1, 0, 0], "r": 0.5, "color": Color(1.0, 0.68, 0.24)},
	"truffes": {"name": "Motte à truffes", "on": "sol", "hits": 0, "pick": 1, "drop": {"truffe": [1, 2]}, "strates": [0, 3, 1, 0, 0], "r": 0.5, "color": Color(0.42, 0.31, 0.27)},
	"ruche": {"name": "Rayon de miel", "on": "mur", "hits": 0, "pick": 1, "drop": {"miel": [1, 3]}, "strates": [1, 3, 0, 0, 0], "r": 0.5, "color": Color(1.0, 0.76, 0.26)},
	"sel_cubes": {"name": "Sel gemme", "on": "sol", "hits": 2, "pick": 1, "drop": {"sel": [2, 4]}, "strates": [1, 0, 3, 2, 1], "r": 0.6, "color": Color(0.98, 0.88, 0.85)},
	"geode": {"name": "Géode de quartz", "on": "mur", "hits": 4, "pick": 2, "drop": {"quartz": [3, 5]}, "strates": [1, 1, 3, 4, 1], "r": 0.6, "color": Color(0.96, 0.84, 0.90)},
	"carcasse": {"name": "Carcasse de géant", "on": "sol", "hits": 4, "pick": 2, "drop": {"grand_os": [2, 3], "os": [0, 2]}, "strates": [0, 0, 4, 1, 1], "r": 1.0, "color": Color(0.92, 0.86, 0.72)},
	"cristal_grappe": {"name": "Grappe de cristal", "on": "sol", "hits": 4, "pick": 3, "drop": {"cristal": [3, 5]}, "strates": [0, 0, 0, 6, 0], "r": 0.7, "color": Color(0.58, 0.82, 1.0)},
	"soufre_event": {"name": "Évent de soufre", "on": "sol", "hits": 3, "pick": 3, "drop": {"soufre": [2, 4]}, "strates": [0, 0, 0, 1, 5], "r": 0.7, "color": Color(0.96, 0.85, 0.28)},
	"obsidienne_lames": {"name": "Lames d'obsidienne", "on": "sol", "hits": 5, "pick": 4, "drop": {"obsidienne": [2, 4]}, "strates": [0, 0, 0, 0, 5], "r": 0.7, "color": Color(0.36, 0.26, 0.46)},
	"gemmes": {"name": "Nid de gemmes", "on": "mur", "hits": 4, "pick": 2, "drop": {}, "strates": [0, 1, 2, 2, 2], "r": 0.5, "color": Color(1, 1, 1), "gems": [{}, {"emeraude": 1.0}, {"emeraude": 0.7, "saphir": 1.0}, {"saphir": 1.0, "rubis": 0.6}, {"rubis": 1.0, "diamant": 0.4}]},
	"malle": {"name": "Malle oubliée", "on": "sol", "hits": 0, "pick": 1, "drop": {"or": [8, 20], "planche": [1, 3], "toile": [0, 2]}, "strates": [1, 1, 1, 1, 1], "r": 0.7, "color": Color(0.98, 0.80, 0.36)},
}

## Atelier. `taille` = cases (largeur, profondeur). `passe` : on marche dessus. `cout` = un prix par niveau.
## `max` = exemplaires permis. `rang` = rang d'atelier requis. `charme` attire les aventuriers. `menu` = ce que le poste ouvre.
const BUILDS := {
	"forge": {"name": "Forge", "cat": "Atelier", "taille": [2, 2], "max": 1, "pts": 6, "charme": 1, "niveaux": ["Foyer de fortune", "Fourneau", "Haut fourneau"], "effets": ["Fond le bronze et le fer", "Fond jusqu'au mithril, pièces mieux chauffées", "Fond l'orichalque, pièces encore meilleures"], "cout": [{"pierre": 12}, {"or": 120, "pierre": 24, "brique": 10, "charbon": 8}, {"or": 900, "brique": 30, "dalle": 16, "grand_os": 4, "charbon": 20}], "blurb": "Sans elle, tu es juste un gobelin dans un trou."},
	"etabli": {"name": "Établi", "cat": "Atelier", "taille": [1, 1], "max": 1, "pts": 3, "menu": "ameliorations", "effets": ["Améliore ton équipement"], "cout": [{"bois": 5, "pierre": 3}], "blurb": "Un clou planté dedans dit : à Raty."},
	"coffre": {"name": "Réserve", "cat": "Atelier", "taille": [1, 1], "max": 3, "pts": 1, "menu": "sac", "effets": ["Donne accès à la réserve commune"], "cout": [{"bois": 6}], "blurb": "Tout ce qui rentre ne ressort pas forcément pareil."},
	"perso": {"name": "Coffre personnel", "cat": "Atelier", "taille": [1, 1], "max": 4, "pts": 1, "menu": "coffre", "effets": ["Un coffre pour tes affaires à toi"], "cout": [{"bois": 6, "fibre": 2}], "blurb": "Fermé à clé. La clé est dessus."},
	"scierie": {"name": "Scierie", "cat": "Atelier", "taille": [1, 1], "max": 1, "pts": 4, "menu": "poste", "effets": ["Débite le bois en planches"], "cout": [{"or": 20, "pierre": 6, "bois": 6}], "blurb": "Attention aux doigts. Et aux oreilles."},
	"taille": {"name": "Taille de pierre", "cat": "Atelier", "taille": [1, 1], "max": 1, "pts": 4, "menu": "poste", "effets": ["Taille les moellons en dalles"], "cout": [{"or": 25, "pierre": 14, "bois": 4}], "blurb": "Tac. Tac. Tac. Aïe. Tac."},
	"four_briques": {"name": "Four à briques", "cat": "Atelier", "taille": [1, 1], "max": 1, "pts": 5, "menu": "poste", "effets": ["Cuit l'argile en briques"], "cout": [{"or": 30, "pierre": 14, "argile": 8}], "blurb": "Fait aussi d'excellentes pizzas, officieusement."},
	"metier": {"name": "Métier à tisser", "cat": "Atelier", "taille": [1, 1], "max": 1, "pts": 4, "menu": "poste", "effets": ["Tisse la fibre en toile"], "cout": [{"or": 35, "planche": 6, "fibre": 6}], "blurb": "Dessus, dessous, dessus, nœud."},
	"cuisine": {"name": "Cuisine", "cat": "Atelier", "taille": [1, 1], "max": 1, "rang": 1, "pts": 5, "charme": 2, "menu": "cuisine", "effets": ["Cuisine avec les ingrédients de la réserve"], "cout": [{"or": 60, "planche": 8, "brique": 6, "charbon": 4}], "blurb": "L'odeur attire du monde. Parfois le bon."},
	"verrerie": {"name": "Verrerie", "cat": "Atelier", "taille": [1, 1], "max": 1, "rang": 2, "pts": 6, "menu": "poste", "effets": ["Souffle le quartz en verre"], "cout": [{"or": 140, "brique": 12, "planche": 6, "charbon": 8}], "blurb": "Souffler, ne pas aspirer."},
	"sertissage": {"name": "Table de sertissage", "cat": "Atelier", "taille": [1, 1], "max": 1, "rang": 2, "pts": 6, "menu": "sertir", "effets": ["Sertit une gemme sur un objet : il vaut bien plus"], "cout": [{"or": 180, "planche": 8, "verre": 3, "toile": 2}], "blurb": "La loupe grossit tout, même l'orgueil."},
	"comptoir": {"name": "Comptoir", "cat": "Boutique", "taille": [1, 1], "max": 1, "pts": 3, "niveaux": ["Comptoir de fortune", "Comptoir de chêne"], "effets": ["Les clients y paient", "Pourboires plus fréquents, clients plus patients"], "cout": [{"bois": 4}, {"or": 120, "planche": 14, "dalle": 4}], "blurb": "La frontière entre toi et leur argent."},
	"etal": {"name": "Étal", "cat": "Boutique", "taille": [1, 1], "max": 8, "pts": 3, "places": 2, "effets": ["2 places d'exposition"], "cout": [{"or": 15, "bois": 6, "fibre": 3}], "blurb": "Rayé, comme dans les vrais marchés."},
	"vitrine": {"name": "Vitrine", "cat": "Boutique", "taille": [1, 1], "max": 4, "rang": 2, "pts": 6, "charme": 3, "places": 2, "prime": 0.15, "effets": ["2 places, les clients acceptent de payer 15 % de plus"], "cout": [{"or": 160, "planche": 8, "verre": 4, "toile": 2}], "blurb": "Derrière une vitre, tout a l'air volé à un roi."},
	"provisions": {"name": "Étagère à provisions", "cat": "Boutique", "taille": [1, 1], "max": 1, "pts": 2, "menu": "marchand", "effets": ["Achète des provisions"], "cout": [{"bois": 6}], "blurb": "Les bocaux du haut sont à éviter."},
	"grande_enseigne": {"name": "Grande enseigne", "cat": "Boutique", "taille": [1, 1], "max": 2, "rang": 1, "pts": 4, "charme": 7, "passe": true, "effets": ["Attire beaucoup les curieux"], "cout": [{"or": 60, "planche": 6, "resine": 3}], "blurb": "On la voit de loin. On la sent aussi, la peinture est fraîche."},
	"lampadaire": {"name": "Lanterne de route", "cat": "Confort", "taille": [1, 1], "max": 40, "pts": 1, "charme": 1, "passe": true, "lumiere": true, "effets": ["Éclaire 3 cases : une route éclairée rassure"], "cout": [{"bois": 2, "resine": 1}], "blurb": "La nuit, il fait nuit. Le jour aussi, remarque."},
	"tente": {"name": "Tente", "cat": "Confort", "taille": [1, 1], "max": 4, "pts": 2, "charme": 2, "menu": "repos", "effets": ["Dors pour finir la journée"], "cout": [{"or": 20, "bois": 4, "toile": 2}], "blurb": "Deux places, si on aime vraiment son prochain."},
	"feu": {"name": "Feu de camp", "cat": "Confort", "taille": [1, 1], "max": 3, "pts": 1, "charme": 3, "lumiere": true, "effets": ["Éclaire et réunit les gens"], "cout": [{"pierre": 5, "bois": 3}], "blurb": "Le premier meuble de l'histoire."},
	"banc": {"name": "Banc", "cat": "Confort", "taille": [1, 1], "max": 8, "pts": 1, "charme": 2, "patience": 6, "passe": true, "effets": ["Les clients patientent plus longtemps"], "cout": [{"planche": 3}], "blurb": "Un gobelin assis ne tombe pas."},
	"table": {"name": "Table ronde", "cat": "Confort", "taille": [1, 1], "max": 6, "rang": 1, "pts": 2, "charme": 4, "patience": 8, "effets": ["Les aventuriers s'y racontent des mensonges"], "cout": [{"or": 15, "planche": 6}], "blurb": "Ronde, pour qu'aucun nain ne préside."},
	"tapis": {"name": "Tapis", "cat": "Confort", "taille": [1, 1], "max": 12, "pts": 1, "charme": 3, "passe": true, "effets": ["Du charme sous les pieds"], "cout": [{"or": 10, "toile": 2}], "blurb": "Cache les taches et les trappes."},
	"pot_champi": {"name": "Champignon en pot", "cat": "Confort", "taille": [1, 1], "max": 12, "pts": 1, "charme": 3, "passe": true, "effets": ["Une lueur douce, un peu de verdure"], "cout": [{"argile": 3, "champignon": 1}], "blurb": "Il s'appelle Gérard."},
	"tonneau": {"name": "Tonneau", "cat": "Confort", "taille": [1, 1], "max": 12, "pts": 1, "charme": 1, "passe": true, "effets": ["Ça fait tout de suite plus commerce"], "cout": [{"bois": 3}], "blurb": "Plein ou vide, il sonne pareil."},
	"statue": {"name": "Statue de Raty", "cat": "Confort", "taille": [1, 1], "max": 1, "rang": 3, "pts": 12, "charme": 18, "effets": ["La renommée, en pierre"], "cout": [{"or": 800, "dalle": 20, "cristal": 6, "obsidienne": 2}], "blurb": "Ressemblance contractuelle."},
}
const CATS := ["Atelier", "Boutique", "Confort", "Routes"]
## Sols de route : plus c'est lisse, plus les aventuriers viennent nombreux et vite. Prix pour une case.
const ROUTES := [
	{},
	{"name": "Gravier", "vitesse": 1.15, "cout": {"pierre": 1}, "rang": 0, "blurb": "Le minimum pour ne plus perdre un client dans la boue."},
	{"name": "Pavés", "vitesse": 1.35, "cout": {"pierre": 3}, "rang": 1, "blurb": "Les chariots passent. Les chevilles aussi."},
	{"name": "Dalles", "vitesse": 1.6, "cout": {"dalle": 2}, "rang": 2, "blurb": "On ose à peine marcher dessus."},
]
## Ce que les postes transforment.
const POSTES := {
	"scierie": [{"de": {"bois": 2}, "vers": "planche", "n": 3}, {"de": {"grand_os": 1}, "vers": "planche", "n": 4}],
	"taille": [{"de": {"pierre": 3}, "vers": "dalle", "n": 2}, {"de": {"obsidienne": 1}, "vers": "dalle", "n": 6}],
	"four_briques": [{"de": {"argile": 2, "charbon": 1}, "vers": "brique", "n": 4}],
	"metier": [{"de": {"fibre": 2}, "vers": "toile", "n": 1}],
	"verrerie": [{"de": {"quartz": 2, "charbon": 1}, "vers": "verre", "n": 2}, {"de": {"cristal": 1, "soufre": 1}, "vers": "verre", "n": 4}],
}
const RANGS := [
	{"name": "Camp de fortune", "pts": 0, "clients": 5},
	{"name": "Atelier de mineur", "pts": 32, "clients": 7},
	{"name": "Échoppe creusée", "pts": 62, "clients": 10},
	{"name": "Halle souterraine", "pts": 110, "clients": 13},
	{"name": "Cité des gobelins", "pts": 180, "clients": 18},
]
## Les routes vers la surface. `flux` = aventuriers par jour sur une route moyenne ; `bourse` = ce qu'ils acceptent de payer en plus.
const ENTREES := {
	"est": {"name": "La vieille route", "flux": 3.0, "bourse": 0.0, "blurb": "Un boyau tordu, mais il mène au village."},
	"nord": {"name": "L'escalier du col", "flux": 3.0, "bourse": 0.25, "blurb": "Des chevaliers, des mages : des gens à bourse ronde."},
	"sud": {"name": "Le quai noir", "flux": 4.0, "bourse": 0.10, "blurb": "Les barges y débarquent des groupes entiers."},
}

const CUSTOMERS := ["Aventurière pressée", "Nain nostalgique", "Mage myope", "Chevalier fauché", "Cuisinier de donjon", "Elfe difficile", "Orc poli", "Collectionneuse"]


func item_name(id: String) -> String:
	return METALS[id].name if METALS.has(id) else ITEMS[id].name


## Prix juste d'un objet forgé {recipe, metal, quality}.
func fair_price(it: Dictionary) -> int:
	var r: Dictionary = RECIPES[it.recipe]
	var gem: float = ITEMS[it.gem].gem if it.get("gem", "") else 1.0
	return roundi(r.ore * METALS[it.metal].value * r.mult * QUALITIES[it.quality].mult * gem)


func craft_name(it: Dictionary) -> String:
	return "%s %s %s" % [RECIPES[it.recipe].name, "d'" + METALS[it.metal].name.to_lower() if METALS[it.metal].name[0] in "AO" else "de " + METALS[it.metal].name.to_lower(), "(%s)" % QUALITIES[it.quality].name.to_lower()]
