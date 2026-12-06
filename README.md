# 🌊 Diorama Shaders

**Projet de shaders sous Unity 6 (URP), réalisé en cours de shaders, novembre 2026.**
Une série d'exercices de Shader Graph, puis un **diorama** complet : île, eau, ciel, nuages et brouillard, avec un **cycle jour/nuit**.

## Le diorama

Scène : `Assets/Diorama/SceneDiorama.unity`

- **Terrain** procédural : hauteur calculée en HLSL, mesh généré par `DioramaMeshBuilder`, sous-graphe `DG_Terrain`.
- **Eau** (`DG_Water`) : 3 vagues de Gerstner, couleur selon la profondeur, mousse et Fresnel.
- **Ciel** (`DG_Sky`) avec soleil et étoiles, **nuages** en bruit animé par le vent (`DG_Clouds`).
- **Brouillard de hauteur** (`DG_HeightFog`).
- **Bords du socle** (`DG_Skirt`) pour l'effet maquette.
- **Cycle jour/nuit** (`DayNightCycle`) et caméra orbitale (`OrbitCamera`).
- Fonctions partagées écrites en **HLSL** : `DioramaFunctions.hlsl`.

## Les exercices

| Scène | Ce qu'elle montre |
| --- | --- |
| `Basics` | Texture, vitre teintée, grillage (alpha clip), see-through, debug de position |
| `BasicWater` | Eau simple animée |
| `AdvancedWater` | Eau plus complète |
| `CustomLighting` | Éclairage custom dans Shader Graph |
| `FogOfWar` | Brouillard de guerre qui se dévoile autour du joueur |

## Lancer le projet

1. Ouvrir le dossier avec Unity Hub (Unity 6, URP).
2. Ouvrir `Assets/Diorama/SceneDiorama.unity`, puis Play.

Les textures et les meshes sont stockés avec **Git LFS** : installer Git LFS avant de cloner.

## Technos

Unity 6 · URP · Shader Graph · HLSL · C#
