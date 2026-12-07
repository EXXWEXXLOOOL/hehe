# Container Wars

2D mobile-first container auction simulator built with Godot 4.

## Current prototype
- Russian-language dark auction interface.
- Single-player auctions against five AI bidder profiles.
- Timed bidding, configurable bid increment, wallet and win/loss flow.
- Scrollable garage with vehicle resale and condition-based valuations.
- Repair system with purchasable engine, body, suspension and electronics parts.
- Dealer market with bot-owned listings and fluctuating prices.
- JSON save/load for balance, garage, spare parts and current dealer listings.
- Progressive catalogue photo loading in batches; each successful photo keeps its author and licence metadata.
- Catalog containing 250 real-world make/model names across 25 manufacturers.
- Original vector illustration for the shipping container.
- Model-specific photo lookup for all catalog entries through CarAPI, which sources photographs from Wikimedia Commons.
- Downloaded car photographs are cached locally in the game and their author/licence attribution is stored for the in-game photo credits page.

## Vehicle photo sources and licensing
CarAPI is an open image lookup service that resolves make/model names to real Wikimedia Commons photographs. It returns licence and attribution metadata with successful results. Individual images can have different licences (including CC BY, CC BY-SA and public domain/CC0). No single licence applies to the whole catalogue. A model may have no exact matching photo; in that case the game keeps its neutral vector fallback instead of using an unverified image.

- API documentation: https://carapi.trustcar.info/
- API source repository: https://github.com/trustcarinfo/carapi
- Wikimedia Commons reuse guidance: https://commons.wikimedia.org/wiki/Commons:REUSE
- Photo credits are cached under `user://car_photos/` and can be reviewed in the in-game "Источники фото" page.
- Before a commercial release, verify each source file's Commons page and comply with its exact licence, including attribution and ShareAlike obligations where applicable.

## Run
1. Install Godot 4.3 or newer.
2. Import this repository's `project.godot`.
3. Press F6/F5 to run the project.
4. An internet connection is required to fetch real model-specific photographs. The first catalogue visit may take time because images are downloaded and cached one at a time.

## Android
Open Project > Export, add an Android preset, install the matching export templates, configure the Android SDK/JDK paths, then export an APK. See the [official Godot Android export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html).

## Art and trademarks
The container and fallback car illustrations are original generic vector artwork. Manufacturer and model names are used for identification. Before public commercial release, review trademark requirements and the licences of all downloaded photographs.

## Roadmap
- Individual model-specific 2D vehicle illustrations and offline asset bundling.
- Container condition/loot tables and multi-car containers.
- Repair, resale, auction locations and progression.
- Save/load and balancing.
- Android export preset and device testing.
