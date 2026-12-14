<img src="logo.png" alt="" width="96" align="right">

# Fish 'n' Chill

Addon WoW Forever : une seule touche pour lancer, ferrer et ramasser le butin, un « plouf » plus
fort pendant la pêche, et un journal de vos prises. Inspiré par
[The Fishing Log](https://www.curseforge.com/wow/addons/the-fishing-log), en beaucoup plus léger.

## Fonctionnalités

- **Une seule touche**, canne à pêche en main : un appui lance, un appui ferre quand ça mord, un
  appui ramasse le butin (si le butin automatique est désactivé). Flotteur tombé trop loin :
  visez-le et appuyez. En combat, la touche continue de lancer et de ferrer.
- **Appât avant de lancer** : sans appât sur la canne, la touche pose d'abord celui choisi dans le
  journal, sauf là où votre compétence suffit déjà pour ne rien rater.
- **Plouf plus fort** pendant la pêche, avec le multiple de votre choix ; vos autres sons gardent
  leur volume. Options pour couper la musique et l'ambiance, garder le son quand le jeu est en
  arrière-plan, et afficher une icône sur le flotteur. Tout revient comme avant à la fin du
  lancer.
- **Journal de pêche** : prises, prises par heure, valeur du butin, compétence de Pêche, ce
  qu'elle a gagné et le détail de son bonus (canne, appât, nourriture), dernière prise (avec un
  halo et une fanfare pour les belles), historique des 50 dernières sessions. Au survol de la
  compétence, celle que la zone demande. Le buff d'un râtelier ou d'une hutte de pêche et
  celui de la nourriture de pêche y apparaissent avec leur temps restant.
- **Scan HV** : estime la valeur de vos prises à l'hôtel des ventes. Lit aussi le scan complet
  lancé par un autre addon (Auctionator…), et peut reprendre les prix d'Auctionator.
- **Poissons boursouflés et coffres** : un bouton « Ouvrir » dans le journal. Leur contenu est noté à
  chaque ouverture, depuis le journal ou les sacs, et donne leur valeur.
- **Armes rééquipées** en fermant le journal.
- Interface en anglais et en français.

Vos raccourcis ne sont jamais modifiés : l'addon pose une liaison temporaire sur la touche
choisie, et chaque action vient de votre appui.

## Installation

1. Copier le dossier `FishNChill` dans `<dossier du jeu>/_forever_/Interface/AddOns/`.
2. Relancer le jeu, ou `/reload` s'il tourne déjà.
3. Choisir la touche dans Options > AddOns > Fish 'n' Chill, ou avec `/fnc`.

## Commandes

| Commande | Effet |
|---|---|
| `/fnc` ou `/fishnchill` | Ouvre les options |
| `/fnc log` | Ouvre ou ferme le journal de pêche |

## Développement

Lua 5.1, comme le jeu. Code et commentaires en anglais ; tout texte affiché passe par `L[...]`
(`Locales.lua`).

```sh
luacheck .                                                              # 0 avertissement attendu
for f in *.lua; do luajit -b "$f" /dev/null || echo "SYNTAX $f"; done   # syntaxe Lua 5.1
```

## Licence

MIT, voir [LICENSE](LICENSE).
