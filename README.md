# Hollow

**Hollow** désigne un espace creux, une ouverture discrète : une petite fenêtre qui apparaît autour de la zone de l’encoche sans transformer le bureau en navigateur permanent. Le nom est distinctif, mémorisable et évoque une interface compacte.

Hollow est un prototype de navigateur macOS centré sur une fenêtre AppKit/WKWebView, prévu pour macOS 12 ou ultérieur et compilé en arm64. Il démarre masqué. Une barre de menus permet de l’ouvrir et les réglages contrôlent notamment le déclenchement au survol.

## Compilation et exécution

Prérequis : macOS 12+, Xcode Command Line Tools (SwiftPM), et signature ad hoc permise par votre politique locale.

```sh
make build       # binaire de release arm64
make app          # .build/release/Hollow.app signé ad hoc
make run          # construit puis ouvre l’application
make install      # copie dans /Applications (autorisation éventuellement requise)
make clean
make zip
```

Le script `scripts/build_app.sh` assemble le bundle et signe l’application avec `codesign --force --deep -s -`. Pour un lancement manuel : `open .build/release/Hollow.app`.

## Utilisation

L’application se lance avec une politique d’activation accessoire, une barre de menus et aucun panneau présenté. Menu de barre : ouvrir/masquer, réglages, quitter. Le panneau est placé au bord supérieur de l’écran principal; sur écran sans encoche, une zone simulée est utilisée. Cliquez dans la zone ou utilisez le raccourci ⌥Espace pour afficher le navigateur; Échap le masque. Le champ d’adresse accepte URL, hôte local ou recherche.

Les données WebKit résident dans le magasin par défaut du système. Aucune télémétrie ni requête réseau applicative n’est effectuée; les pages ouvertes communiquent avec leurs propres services web.

## État et limites

Version initiale 0.1.0. Les réglages sont conservés dans `UserDefaults`. Le code est organisé en composants AppKit. La barre de navigation et les contrôles essentiels sont implémentés; les fonctions multi-onglets avancées, le redimensionnement par poignées, les réglages exhaustifs, les préférences de fermeture, les permissions média explicites et le menu d’édition complet restent à compléter. L’app ne restaure pas de page au démarrage. Vérification de compilation à effectuer sur macOS avec les outils Apple : un environnement Linux ne possède ni AppKit ni le SDK macOS.
