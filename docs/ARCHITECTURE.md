# ocico store — Architecture & Roadmap

This is the durable reference for *why* this project is built the way it is, and
*what's left*. It's meant to survive across sessions/agents/machines — unlike
chat history or any single assistant's private memory, this file ships with the
repo. Keep it up to date as phases complete or decisions change.

## What this is

A Pokémon TCG e-commerce store (singles, sealed product, future graded cards)
for the Brazilian market: web storefront, admin with inventory control, payment,
freight calculation, landed cost of imported stock (product is imported from
JP/US; the store pays the import duty, the customer never sees it), and
monetary flow reporting. Storefront and admin live in the same
Rails app/server.

The owner has a strong Laravel + PHP + React background and deliberately chose
**Ruby on Rails + Solidus** to learn a different stack, while still wanting
something production-grade, not a toy.

**The system is built almost entirely by AI coding agents.** This is the single
biggest constraint shaping every decision below: favor strong, well-documented
conventions and officially maintained gems over obscure ones, extend via
decorators (never edit gem/core files), and treat the test suite as the primary
correctness mechanism — especially for money/tax/stock logic, where mistakes
are expensive and an agent won't always notice it broke something subtle.

## Guiding principles

- **Monolith, one Rails app.** Store, admin, and API (if ever needed) share one
  codebase and one deploy.
- **Never edit Solidus core files.** All customization goes through
  `app/overrides` (decorators/additive files) or native extension points
  (calculators, payment methods, shipping calculators, `Spree::Config`). This
  keeps `bundle update solidus` safe and diffs reviewable.
- **Convention over invention.** When Solidus/Rails has a documented idiomatic
  way to do something, use it. Don't let an agent invent a parallel mechanism.
- **Tests are the specification.** Any change touching money/tax/stock/freight
  needs RSpec coverage. CI green is the practical substitute for line-by-line
  human review of agent-written code.
- **Commit convention:** never bundle everything into one commit. Each commit
  is one discrete task, message formatted `[category]: message`, category
  lowercase (`feat`, `fix`, `refactor`, `style`, `chore`, `test`, `docs`),
  **message always in English** even though the team communicates in
  Portuguese. Example: `[feat]: add Pix payment method decorator`.

## Data model: Pokémon TCG on Solidus's native mechanisms

Deliberately reusing Solidus's built-in mechanisms instead of custom tables —
an agent is less likely to get a well-known API wrong than a bespoke schema.

| Concept | Solidus mechanism |
|---|---|
| Card / product | `Spree::Product` (one product per card or sealed item) |
| **Origem** (country of origin) | `Spree::Taxonomy` "Origem" + one taxon per country, flag emoji after the name |
| **Tipo** (Booster Box, ETB, …, Cartas Avulsas) | `Spree::Taxonomy` "Tipo" + one taxon per format |
| **Coleções** (the set) | `Spree::Taxonomy` "Coleções" + one taxon per set, ordered by `released_on` |
| Rarity, card number, set, artist | `Spree::Property` + `Spree::ProductProperty` (`rarity`, `card_number`, `set`, `artist`). `set` ("Coleção") and `artist` ("Artista") are picked from a list in the classic admin instead of typed (`PropertyChoices`, `app/overrides/admin_property_value_select.rb`) and linked on the product page (`ProductPropertiesHelper`): `set` holds a collection's name and links to it; `artist` holds a name from the `artists` table and links to Cartas Avulsas filtered by that artist. A value naming nothing current shows as plain text |
| Artist (illustrator) | Our own `Artist` table (not a taxonomy: it isn't a way to file products, only a property value and a filter), managed under Products → Artists in the admin. Only the owner's favourite illustrators, started from `FavoriteArtists`; names kept exactly as typed (case included) and always listed alphabetically ignoring case. Renaming an artist renames the property values too |
| Condition (NM/SP/MP/HP/D) | `Spree::OptionType` "condition" — a real variant axis (distinct SKU/price/stock/photos) |
| **Idioma** (ENG/JPN/POR/…) | `Spree::OptionType` "language" — a variant axis too, one value per language Pokémon cards were officially printed in |
| Holo (F/RF/SF/CF/CI/PB/MB/ER) | `Spree::OptionType` "holo" — the holofoil pattern (Foil, Reverse Foil, Shattered Foil, Cosmos Foil, Cracked Ice, Poké Ball Reverse, Master Ball Reverse, Energy Reverse), a variant axis since a Reverse Foil and a Foil of one card are separate stock (`CatalogOptions::HOLOS`) |
| Stamp (Holiday Calendar/Pre-Release/League) | `Spree::OptionType` "stamp" — a variant axis too: the stamped promo and the plain card are separate stock (`CatalogOptions::STAMPS`). More are added in the admin's Option Types screen (no screen of its own — owner's call). Its values have no code: a stamped variant's tab says just "Stamp" ("NM / ENG / Stamp", `CatalogOptions::TAB_LABELS`) and the summary under the price names it ("Stamp: Pre-Release"). Not a product property, because it belongs to one variant, not the card |
| Grading (future: PSA/BGS) | `Spree::OptionType` "grading" — modeled since Fase 1, not yet used on any product |
| SKU | `Spree::Variant#sku` |
| Country of origin (import duty) | `country_of_origin` column on `spree_products`, **derived from the Origem taxon** — product-level, not variant-level |

Those three taxonomies are the whole navigation: the header lists them (see
"Storefront navigation" below) and the search sidebar filters by them.

**Option values carry their own short code.** Each value's `name` is the
code the storefront's variant tabs show, uppercased (`nm` → "NM", `jpn` →
"JPN"); the `presentation` is the long form in the purchase options. The
lists live in `CatalogOptions` (`app/models/catalog_options.rb`), shared by
the seed and by the migration that brought them to existing databases
(production seeds only once). Languages use ISO 639-2 codes, except Chinese,
split into ZHT (Traditional) and CHN (Simplified; was ZHS until 2026-12-16, renamed in place). LP was renamed SP (Slightly Played) and DMG
became D on 2026-12-16 (owner's call), in place, so variants kept their value;
SKUs that spell the old code were left alone.

**Origem and Idioma coexist, on purpose (2026-12-16), and Idioma drives Origem.**
A `language` option type existed once and was removed, because the printing
origin decides the language and two places could disagree. It came back as a
*variant* axis at the owner's request, so one card can be sold in several
languages with its own price, stock and photos. To keep the two from
disagreeing, a variant's language now sets its country (`LanguageOrigins`:
ENG→EUA, JPN→Japão, POR→Brasil, KOR→Coreia do Sul, CHN→China, IND→Indonésia
— only the countries that have an Origem taxon, found by the flag in its
name; other languages map to nothing). The product's Origem taxons are kept
equal to its variants' countries whenever a variant is saved, removed or
gets an option value (`app/overrides/variant_origin.rb`), so the País menu
and filter find it under each; a product whose variants map to no country
keeps the Origem picked by hand. The product page's variant summary shows
"Origem: Japão 🇯🇵" for the selected tab.

**One thing here replaced an earlier model and should not be reintroduced:**

- There is no "Set" taxonomy. It was renamed to "Coleções" in place, so
  existing taxon/product links survived.

`spree_taxons` gained a nullable `released_on` date. Taxons otherwise carry
only a manual position, and the header needs "the seven most recent
collections" to mean something real. It is meaningless for the Origem and Tipo
taxonomies, hence nullable.

Collections are managed in the admin under **Products → Coleções**
(`Spree::Admin::CollectionsController`, a classic-admin screen reachable from
both admins' menus): name, set code (kept in the taxon's `description`),
release date, country and sprite. Solidus's taxonomy tree can't edit those, and
a collection is always a flat child of the taxonomy root, so it gets its own
list/form instead. The extra fields (`app/overrides/collection_taxon.rb`):

- `country_iso` — where the set was released; its flag (built from the ISO code,
  no table) sits right of the set code on `/colecoes`. NULL is "Internacional",
  the English/Portuguese release, shown with the Brazilian and US flags.
- `sprite` (Active Storage, PNG/GIF/WebP ≤ 2 MB, served through the permanent
  proxy route like product images) plus `sprite_credit_name`/`_url`. The admin
  adds the sprites' 1px white outline on upload (`Collections::SpriteOutline`,
  libvips — pixel-identical to `script/collections/add_sprite_outline.py`, but
  growing the canvas so an edge-touching sprite is outlined all round) and
  stores the result as PNG, so the original is what gets uploaded. Unlike
  product photos (processed outside the store, see the photo toolkit), this is
  a fixed, deterministic filter with nothing to review by eye. The sprite shows
  on the collection's card on `/colecoes` and right of the name on the
  collection's own page (`collections/_sprite_stack.html.erb`, both places).

The sprites used to be loose files in `app/assets/images/collections` matched
to collections by slug in code; `bin/rails collections:import_sprites` attaches
those files once (it skips any collection that already has a sprite). After
that the folder is only the source those uploads came from.

Re-running the seed creates missing collections but no longer overwrites an
existing one's code or date — those are the admin's now.

Stock: native `Spree::StockLocation`/`Spree::StockItem` are enough for a
single-warehouse operation.

Seeded via `db/seeds/catalog.rb` (idempotent, safe to re-run): the six origins,
the seven types, and thirteen collections — the ten actually stocked, plus
Paldea Evolved, Obsidian Flames and 151, which are kept only because the eight
sample products are real cards from them and remapping them would mean
inventing card numbers. **All of that last group is demo data** and goes
together when a real catalog import lands.

## Brazilian addresses

Solidus' address is two free-form lines; Brazilian addresses (and Correios,
Boleto, Melhor Envio) want street, **number** and **neighbourhood (bairro)**
separately, plus an 8-digit **CEP**. So `spree_addresses` gained
`street_number` and `neighborhood`; `address1` is the street, `address2` the
optional complement. They also gained `tax_document`, the person's **CPF or
CNPJ** (digits only): no shipping label is issued without the recipient's, so
it is the form's first field. `TaxDocument` validates and formats it.

- Rules live in `app/overrides/brazilian_address.rb` and apply to **BR
  addresses only**: CPF/CNPJ, number and neighbourhood required, CEP normalised to
  `00000-000` and validated. Other countries keep Solidus' stock rules — the
  inherited spec suite (and Solidus' factories) build US addresses.
  Its callbacks are registered by method name on purpose: **deface loads every
  file in `app/overrides` a second time**, and only symbol callbacks are
  deduplicated (`validates ...` would register each rule twice).
- Checkout form (`checkouts/steps/address_step/_address_inputs`) follows the
  Brazilian order with CEP first; `address_lookup_controller.js` masks it and
  fills street/neighbourhood/city/state from ViaCEP (called from the browser;
  on failure the customer just types).
- Addresses saved before the CPF/CNPJ existed are invalid, and Solidus won't
  start a checkout from an invalid saved address. `CheckoutsController`
  prefills the form from them anyway, so only the missing field is typed in.
- The CPF/CNPJ shows in the admin order page's summary
  (`app/overrides/admin_order_tax_document.rb`), next to the address and in
  the store's paid email. The customer's order page leaves it out, since guest
  order links carry a token. Boleto's payer field starts from it. Alphanumeric
  CNPJs aren't accepted yet.
- Both admins' address forms carry the three fields: the classic admin through
  copies of `spree/admin/shared/_address_form` / `_address` in `app/views`
  (re-check them when bumping solidus_backend). solidus_admin uses
  `OcicoAdmin::ContactAddressFieldsetComponent`, registered in
  `config/initializers/solidus_admin.rb`. It extends the field list of
  solidus_admin's "contact" fieldset rather than copying a template, so it
  needs no re-copy (it replaced a template copy when solidus_admin went to
  0.5).
- Permitted params: `config/initializers/brazilian_address.rb`.

## Storefront navigation

The header carries four entries, and the search sidebar the same three
dimensions as combinable checkbox filters:

    País ▾ · Cartas Avulsas · Produtos ▾ · Coleções ▾

- **País, Produtos, Coleções** are dropdowns: hover opens them, a click *pins*
  one open until a click lands outside. That pinning is the whole reason
  `nav_dropdown_controller.js` keeps a `pinned` flag — otherwise moving the
  pointer away would close a menu the user deliberately clicked open.
- **Cartas Avulsas** is a plain link and closes the row: it is a product type
  like the others in the data, but a single destination rather than a group.
- The filter box has one more group, **Artista**, last, on the Cartas Avulsas
  page and each collection's page only — the listings of cards
  (`TaxonFiltersHelper#artist_filter_for?`, `app/overrides/artist_product_filter.rb`).
  A product page's artist links to Cartas Avulsas with it ticked.
- **Coleções** lists the seven most recent by `released_on` and ends in "Ver
  todas as coleções...", which goes to `/colecoes` — a page about the
  collections themselves, routed outside the taxon glob for that reason.

All three are dropdowns rather than flat links because six country names
written out in the bar overflowed into the search field at every width from
1280px up; the nav alone wanted ~940px. On `lg` the header row switches from
flex to the same twelve-column grid the page content uses, so the logo occupies
the two columns the sidebar sits under and the nav starts exactly where the
page title does.

The header sits flush with the top of the page, inset 1rem from the sides (capped
just wider than the content on large monitors), with square top corners and rounded bottom ones. Below `3xl` (1536px: phones to notebooks) it
is shorter — 72px on `lg`, 57px on phones and tablets, against 100px on
large monitors — with a shorter awning, a smaller logo and a 14px nav. The
heights and the scallops' width are custom properties on `.shop-header`; keep
the width between 2 and about 2.7 times the awning's height, since wider looks
stretched and narrower crowds a notebook with scallops
(`application.tailwind.css`).

The queries behind all of this live in `app/helpers/main_navigation_helper.rb`,
shared by header and sidebar. The sidebar's filters are in
`app/overrides/taxonomy_product_filters.rb` and use a **subquery, not a join**:
chaining two scopes onto one `joins(:taxons)` asks a single joined row to match
two different taxons at once, so combining any two filters silently returned
nothing — a failure that surfaces as "no products found" rather than an error.

**What the filter box offers** (`TaxonFiltersHelper#applicable_filters_for`):
País, Produtos, Coleções and Condição, then Artista where it applies, each
section's options in alphabetical order (accents and case ignored) — except
Condição, which keeps the order of the option type's values in the admin,
best to worst (M, NM, SP, MP, HP, D; owner's call, 2026-12-18). Coleções and Artista list only what the
page's own products carry: on `/pais/brasil`, only collections with an
available product from Brazil; on Cartas Avulsas or a collection's page, only
artists credited on an available product there — anything else would empty
the page. "The page's products" means before anything in the box is ticked
(`#listed_products`, mirroring the searcher's base scope), so ticking one
option doesn't make the others vanish. A collection's page has no Coleções
section, a product type's page (Cartas Avulsas included) no Produtos
section, and a country's page no País section. The price range is out of the box (to get a place of its own on the
page); `app/overrides/price_product_filter.rb` still defines it.

**"Ordenar"** sits beside "Filtros" (`shared/search/_sort`, `app/models/product_sort.rb`):
A-Z, Z-A, by price (the card's, see below) and by the
release date of the product's first collection (the first it was filed
under), passed as `?ordem=a-z` etc. Products without a price or a collection
go last either way; ties go to the name. All products defaults to A-Z (the
owner's rule); a category's page keeps Solidus's order (the order products
were filed under it) until one is picked. The filter box's search and its
"Limpar Filtros" keep the order. Every sort expression avoids ASC/DESC inside
its subqueries (MIN() instead of ORDER BY ... LIMIT 1): on a category's page
Rails copies the order terms into an ids-only DISTINCT query and strips those
words from them, subqueries included — see the top of `ProductSort`.

**The price range** sits on a line of its own under "Filtros"/"Ordenar",
exactly as wide as the two (`shared/search/_toolbar`, `_price_range`,
`price_range_controller.js`, `app/models/price_range.rb`). A two-handle
slider over 20 stops — every R$100 up to R$1.000, then every R$1.000 up to
R$10.000 — all equally spaced; the handles are two range inputs over one
track, so they snap and work from the keyboard, and the top one always stays
a stop above the bottom one. A handle at either end leaves its bound empty:
no floor, or no ceiling (the right end means "R$10.000 and above", so the
page starts out listing everything). "Valor personalizado" opens De/Até,
typed the bank-app way (digits fill in from the cents: 0,03 → 0,39 → 3,99 →
39,90) and synced with the slider both ways — dragging fills them, typing
moves the handle to the nearest stop covering the amount (down for De, up
for Até) while the filter uses the exact amount. Até at or below De is
flagged and not applied.

**Filtered on the server, refreshed without a reload** (owner's call,
2026-12-18, over a front-end-only filter): each change waits 300ms, fetches
the page with `?preco_min=&preco_max=` and swaps only `#products-results`,
then puts the bounds in the address bar, the filter box's hidden fields and
the links marked `data-price-range-carry` ("Ordenar", "Limpar Filtros"). A
front-end filter would only have seen the page on screen — the listings are
paginated, now 48 a page (`products_per_page`, Solidus's default is 12).
Prices are the cards' (`ProductSort.card_price`); the range doesn't narrow
the filter box's options.

**Breadcrumbs follow the header, not the taxonomy tree**
(`app/components/breadcrumbs_component.rb`). The generator's version put a
"Produtos" crumb before every category and linked each taxonomy's *root*
taxon, whose listing is every product in that taxonomy — i.e. every product,
unfiltered — so climbing back from a collection landed on a meaningless page.
Now a collection sits under `/colecoes` (`Início / Coleções / Obsidian
Flames`), a product type under `/produtos`, and Cartas Avulsas and the
countries directly under Início (top-level in the header; the countries have
no page of their own). A product page follows the primary taxon if an admin
picked one, else the product's collection, else its type. Taxonomies the
header doesn't list keep the generator's trail.

**Category URLs are in the store's words, not Solidus's `/t/`**
(`app/models/taxon_sections.rb`). Each taxonomy the header lists has its own
prefix — `/colecoes/obsidian-flames`, `/produtos/booster-box`, `/pais/japao`
— so `/colecoes` → `/colecoes/<collection>` is an actual hierarchy. Cartas
Avulsas, a product type in the data but top-level in the header, is `/cartas`. The generator's
`/t/<root permalink>/<taxon>` exposed the root's permalink (still `set` where
the Coleções taxonomy was renamed in place) and gave each root a page listing
every product. Under a prefix a root has no address: `TaxonsHelper#taxon_seo_url`
sends it to the page that lists the taxonomy (`/colecoes`, or `/produtos` for
Tipo and Origem). `/t/*` stays: for any other taxonomy, and so old links still
work — `TaxonsController#load_taxon` answers any address that isn't a taxon's
current one with a 301 there, query string kept (that also covers a permalink
from before a collection was renamed). Build taxon links with
`taxon_seo_url`, never `nested_taxons_path`. Product pages are fragment-cached
with taxon links inside, so after a deploy that changes them, pages cached
earlier keep the old links (still working, through the 301) until the product
changes or `Rails.cache.clear`.

**Products are in Portuguese too** (`config/routes/storefront.rb`,
`app/models/product_paths.rb`): all products at `/produtos`, a product type
at `/produtos/<type>`, and a product's page under its type,
`/produtos/booster-box/<slug>` — except a single card, under the singles'
own page: `/cartas/<slug>`. A product with no type goes under
`/produtos/outros/`. `product_path`/`product_url` (and `link_to product`)
build this everywhere — a `direct :product` in `config/routes.rb`, since the
`resources :products` route is gone — and also take a bare slug or id, the
way Solidus's own code calls them. A `direct` helper builds a full URL even
for `_path`, so code without a request (both admins' "see it in the store"
links, set in `config/initializers`) uses `ProductPaths.path`. The page
answers at any of those addresses, and at the old English `/products/<slug>`
and `/tipo/*`, with a 301 to the product's own, query kept
(`ProductsController#load_product`); `/products` redirects to `/produtos`.
The Tipo taxonomy is flat: a nested type would make a two-segment
`/produtos/a/b` read as a product.

## Home page blocks

`HomeController` picks each block on purpose (it used to be the first twelve
products in database order, split in fours):

| Block | Products |
|---|---|
| Top banners (the very top, one at a time, arrows to step through) | not products: the owner's art (`Banner`), the active ones in their order, managed under **Banners** in solidus_admin; none active, no band |
| Destaques (all in one row filling the first screen on desktop, two per row below lg; the whole card is the link) | marked **Destaque na home** in the admin (`spree_products.featured`), most recently edited first, up to 4; one with a **Valor de mercado** (`spree_products.market_value`) shows it struck through next to its first variant's price, as a sale |
| Cartas em Destaque | newest singles ("Cartas Avulsas"), up to 12; "Ver tudo" links to that listing |
| Catalog call to action | newest sealed products (everything not a single) |
| Chegaram Agora | newest sealed products after the call to action's, up to 12 — never singles, which Cartas em Destaque already covers (owner, 2026-12-18) |
| Banner (one at a time, arrows to step through) | marked **Show on banner** in the admin (`spree_products.show_on_banner`), most recently edited first, up to 3; none marked, no banner |

The two rows (`home/_collection`, `paged: true`) are one sideways-scrolling
row each: from md up four cards show at a time, paged with arrows like the
cards' own at the row's sides (`row_pager_controller.js`), not circular — each
arrow hides at its end, both when everything fits; on phones two and a bit
show, scrolled with a finger, no arrows (owner, 2026-12-18). A card in a row
never takes a swipe for its variants: that's the row's scroll.

"Newest" = `available_on`. A product appears once on the page — each block
skips what an earlier one shows — and an empty block isn't rendered. The
banner is the exception: the owner's own pick, shown even when a card above
has the same product (until 2026-12-10 it was simply the call-to-action
block's third product, repeated). Both flags are checkboxes in both admins:
solidus_admin through `OcicoAdmin::ProductShowComponent` (a copy of
solidus_admin 0.5.2's product page plus the fields — re-copy when bumping
it), the classic admin through Deface overrides
(`app/overrides/admin_product_featured_field.rb`, `admin_product_banner_field.rb`
— the latter hooks onto the former's field, hence its `sequence`). Both admins
still run in English, so the label shown there comes from
`config/locales/en/admin.yml`.

**Top banners** (`Banner`, `home/_top_banners`; owner, 2026-12-20). Each is
the owner's art as two transparent images — desktop, drawn at 2772×1216 (the
1386px content column by 608px, at 2x), and phones, 1080×1030 — over a
background colour of their choosing that fills a full-width band, styled
like the product banner further down and, from md, exactly as tall as it
(owner, 2026-12-20; the height is that banner's own layout reproduced in
CSS, with container units for the page width — see the partial). The art is
shown whole (`object-contain`), never cropped: on a screen of another shape
the colour simply shows more around it. Served as WebP variants (transparency
kept). The arrows are the product banner's, `banner_carousel_controller.js`,
wrapping around, shown only with two or more; each slide's
`data-banner-color` repaints the band and its `transition-colors` fades
between colours. With two or more there's also a dot per banner (the current
one filled, each a button to its banner) that takes no room of its own — on
phones between the arrows, from md over the bottom of the art — and the band
moves on to the next banner by itself every 5 seconds, wrapping around; any
change by hand starts that wait over (owner, 2026-12-22). Both are the
controller's opt-in `dot` targets and `interval` value, which the product
banner doesn't use. Managed only in solidus_admin — the owner never uses the
classic admin (2026-12-19), so it has no screen there: a menu item after
Products (`config/initializers/solidus_admin.rb`),
`SolidusAdmin::BannersController` (routes drawn into solidus_admin's engine
in `config/routes.rb`), `OcicoAdmin::BannersIndexComponent` (solidus_admin's
own list, plus an "Order" number field per row that "Save order" sends to
`#positions`; `Banner.reposition!` renumbers 1, 2, 3…, a number just typed
winning a tie) and `OcicoAdmin::BannerFormComponent` (name — also the
image's alt text —, colour, active, and the two uploads, PNG or WebP). The
admin's Tailwind build scans `app/components/ocico_admin` for these classes.

The band starts and ends in a torn paper edge across the whole page width
(owner, 2026-12-22): the colour tears off raggedly, above and below, over a
strip of torn fibre in the page's own background colour — sand, black in dark
mode (owner, 2026-12-22) — that casts a soft shadow on the page, away from
the band (`.torn-edge` in `application.tailwind.css`). The two outlines —
`images/torn-edge/paper.svg` for the colour, `strip.svg` for the fibre — were
traced from a torn-paper vector (EPS) the owner supplied: rendered by
Ghostscript, each column's edge found in the raster, simplified into one path
apiece. The top edge uses the same outlines turned 180° (`paper-top.svg`,
`strip-top.svg`), so it isn't a mirror of the bottom one. The section is
masked to the colour's outlines, so the tears follow whatever colour the
carousel fades to; each fibre strip is a separate element behind it. From md
both edges come out of the band's height, which stays the product banner's;
the art's box is that much shorter.

The featured row is sized in the browser: `fill_viewport_controller.js`, on
a wrapper around it and the top banners in `home/index`, measures what's left
of the screen below its top (the header's height changes with the width and a
flash message can sit above), and the row takes that height. The cards are
two rows of the row's CSS subgrid, so their bands share one height and the
photos above them another. The market value only exists on a featured
product — `app/overrides/product_market_value.rb` clears it on save
otherwise, and the classic admin's field is disabled while the checkbox is
off. Where the card is too narrow for the button, the market value and the
price on one line (four across below about 1440px, and phones), a container
query moves the two values to a line of their own above the button.

**Sales: "Preço original", per variant** (`spree_variants.original_price`,
`app/overrides/variant_original_price.rb`, `PriceTagHelper`). Above the
variant's price, it puts the variant on sale: the original is shown struck
through in light gray, the price under it in Vintage and dark green
(`--color-sale`) — on the product page (following the tabs,
`variant_price_controller.js`), the product cards, the home page's blocks
and the cart's lines. The featured card keeps its own layout, the struck
value beside the price, and strikes the original instead of the market
value (its price is dark green either way); the pink banner uses white and black, its own colours, since gray and
green don't read on it. The price stays what's charged: to put a variant on
sale the owner lowers its price and keeps the old one here, and checkout,
the cart's totals, the order page and the emails show the price alone.
**Not the cost price** (owner's call, 2026-12-18): that's the landed cost,
for margins (see "Import duty"), and treating "cost below price" as a sale
would have sold any product with a real cost filled in at cost. Edited on
the classic product form (the master's), the variant form, and
solidus_admin's product page.

**A product is listed at the price its page opens on**
(`app/overrides/product_card_variant.rb`, `Spree::Product#card_variant`): the
first variant by position with options and a price, or the master for a
product without variants — the same variant `ProductOptionsHelper#default_variant`
selects as the page's first tab. Every card (listings, home rows, the CTA
block, the banner, the featured cards) shows that variant's price and sale,
and sorting by price and the price range use it too (`ProductSort.card_price`,
the same pick in SQL). Cards used to show the master's price and "Preço
original", which a product with variants isn't sold at: a variant on sale
showed at its master's old price, unstruck (Booster Gem Pack Vol. 6,
2026-12-18). In production the master's price was the first variant's on
70 of the 72 products with variants then; the other one, Sliggoo, lists at its
first tab's R$7,50, not its cheaper SP's R$7,00.

**Units left, above a product's name** (`StockNoticeHelper`,
`products/_product_header`; owner's spec, 2026-12-18): one unit on hand says
"🔥 Última Unidade" in Vintage and the fire emoji's orange (`--color-ember`),
more says "Unidades disponíveis: X" in Compagnon and the sale green. It's the
variant shown's, swapped per tab by `variant_price_controller.js` from each
radio's `data-stock-notice`. Nothing for single cards (almost always one of
each, so every card would read "last unit"), sold-out variants or variants that
don't track inventory. Units on hand, not minus the visitor's cart. The page is
fragment-cached, but every stock change touches the variant and so the product
(no `inventory_cache_threshold`), so the count is never stale.

**Product cards can be browsed in place** (`ProductCardComponent`,
`browsable: true` from the listings (`products/_products_grid`), the home
page's rows (`home/_collection`) and the three cards beside its call to
action (`home/_collections_with_call_to_action`, the same component in its
`:cta` layout, on a white band); `product_card_controller.js`; owner's spec,
2026-12-18). With more than one
variant, a pink count at its top left and white arrows over the photo's sides
go through the variants (`Spree::Product#card_variants`, the page's tabs) round
and round, as does a sideways swipe on a touch screen (`touch-action: pan-y
pinch-zoom` on the card; a swipe ending on a link doesn't follow it). The
photo (sliding: "next" pushes it out to the left and the next variant's in
from the right, "previous" the other way — owner, 2026-12-18), the price (one
server-rendered per variant, the others hidden) and both links follow: past the first variant they carry `?variante=<id>`, which
`variant_tabs_controller.js` reads to open the page on that tab — on the
client, since the page is fragment-cached whole. A variant with no photos of
its own shows the first variant's, as its tab does. Hovered with a mouse
(pointer events, `pointerType` "mouse", so a tap never triggers it), the card
lifts and grows a little with a soft pink shadow (`.product-card--hovered`)
and, when the variant shown has more than one photo, cross-fades through them
every 1.5 s with a dot each, the current one pink; leaving goes back to the
first. Only the photo on show loads with the page; the others load when
they're about to show. "Você também pode gostar" (`home/_collection` on the
product page) keeps the plain card (owner's call). A home row scrolls sideways
(at every width), so there a swipe is left to the row (`.product-card--in-row`);
the row has room above and below for what sticks out of a card, which its
scrolling would otherwise clip.

**"Você também pode gostar"** (owner's rules, 2026-12-19; `SimilarProducts`):
up to 6 products in a paged row like the home's (four at a time, arrows from
md up), only of the shown product's kind — singles for a single, sealed for
sealed — on sale and in stock (units on hand, or no stock tracking: the stock
is backorderable, so Solidus's `can_supply?` can't tell). The rules only
order, never filter. Sealed: same collection, then same product type, then
same country. Singles: a Pokémon in common, then collection, then country.
Ties: most recently registered first. The Pokémon are **Pokémon na carta**
(`spree_products.contained_pokemon`), free text on the admin's product form
under the categories, saved lowercase without accents, comma-separated when
there's more than one (`ContainedPokemon`); a match is a whole name in common.

**"🔥 Última unidade!" on a card** (owner's spec, 2026-12-18): over the top
right edge of any product card whose shown variant has one unit left — half on
the card, half above it, from just right of its middle to just short of its
right edge, in Vintage and `--color-ember` on white with a thin orange outline,
sized to the card's width (`cqi`). Never on a single card, like the product
page's line. To stick out, it sits in the `<li>`, which no longer clips (the
`<article>` inside does), so it lifts with the card on hover; a browsable card
shows or hides it as its variant changes (`lastUnit` per variant).

## Payment (Fase 2 — cards on Stripe, Pix/Boleto on Mercado Pago)

**Decision: cards on `solidus_stripe` (official gem, Payment Intents); Pix and
Boleto on Mercado Pago's Orders API.** Do *not* build a custom *card* gateway
— that's real payment-handling code (authorize/capture, chargebacks, partial
refunds) with no Solidus reference implementation to pattern-match against,
exactly the kind of code most likely to have expensive bugs.

**Why Pix/Boleto are not on Stripe** (changed from the original plan, which
had them as Stripe subclasses): verified 2026-10, Stripe's Pix for Brazilian
accounts is **invite-only and requires 60 days of processing history**, which
doesn't fit a launch timeline; Stripe's Boleto **can't be refunded at all**;
and neither supports manual capture. Pix/Boleto are also far simpler than
cards — create a charge, wait for "paid", no capture, no chargeback — so the
custom-gateway risk that argued for Stripe mostly doesn't apply to them.
Mercado Pago was picked over Asaas/Efí/Pagar.me for: HMAC-signed webhooks,
mandatory idempotency keys, partial Pix refunds, instant Pix settlement, CPF
accepted, and a sandbox that simulates Pix approval. Cost: two providers to
reconcile in Fase 4's cash-flow report.

### Pix/Boleto — how it works (`app/models/mercado_pago/`)

- `MercadoPago::PixPaymentMethod` / `BoletoPaymentMethod` are ordinary
  `Spree::PaymentMethod` subclasses (registered and given their static
  credentials in `config/initializers/mercado_pago.rb`, seeded by
  `db/seeds/payment_methods.rb`, never offered in the admin's "new payment"
  form). `auto_capture?` is hard-wired `false`.
- **Completing the order creates the charge** (Spree's authorize step →
  `MercadoPago::Gateway#authorize` → `POST /v1/orders`) and leaves the payment
  **pending**, `payment_state: balance_due`. The QR code / boleto line is kept
  on `MercadoPago::PaymentSource` and shown on the order page. The Spree
  payment's `gateway_order_id` is the idempotency key, so a retried request
  can't create a second charge.
- **`MercadoPago::PaymentSynchronizer` is the only thing that moves money
  state.** It reads the order from the API (never trusts a webhook body) and,
  under a row lock on the still-pending payment: `processed` → capture event +
  `complete!`; `expired`/`canceled`/`failed` → `failure!` and **cancel the
  Spree order, which restocks it** (agreed: stock is held while a Pix/Boleto is
  unpaid — Pix expires in 4h, `Gateway::PIX_EXPIRATION`; Boleto in 3 days). A
  paid amount below the payment's amount leaves it pending and logs an error.
- Triggered by the webhook (`POST /webhooks/mercado_pago`: HMAC check, then
  enqueue `MercadoPago::SyncPaymentJob`, `critical` queue) and by
  `MercadoPago::SyncPendingPaymentsJob` every 15 minutes in production
  (`config/recurring.yml`) — a missed webhook delays a transition, never loses
  it.
- **The order page updates itself.** While a Pix/Boleto is pending, its
  partial renders `turbo_stream_from order`; when the synchronizer changes the
  payment's state it calls `Turbo::StreamsChannel.broadcast_refresh_to(order)`
  and the page re-fetches and morphs in place (`turbo_refreshes_with morph` in
  `orders/show`), so the QR code becomes "Pagamento confirmado" by itself. The
  broadcast carries no order data and the stream name is signed, so it can't
  leak one customer's order to another. Runs over Action Cable on Solid Cable
  (`/cable`, same-origin only — checked through kamal-proxy, 101 for
  ocico.store, refused for other origins).
- **Pix needs a Pix key on the receiving account.** A brand-new Mercado Pago
  account has none, and every Pix charge then fails with a bare
  `processing_error` (the order is created, its payment isn't). Registering a
  random key fixed it on 2026-11-20. Customers see a pt-BR message
  (`checkout.mercado_pago.charge_failed`); Mercado Pago's own text goes to the
  log and the payment's log entry (`detail`).
- Void cancels the Mercado Pago order (only works while unpaid; Spree then
  falls back to a refund). Refunds use `POST /v1/orders/:id/refund` with an
  explicit amount, so partial refunds work. All of the above was exercised
  against the real sandbox, not only stubs.
- **Boleto needs a split street/number/neighbourhood address** — sent from
  the address's own `street_number`/`neighborhood` columns (see "Brazilian
  addresses"). Addresses saved before those existed fall back to parsing
  "Rua X, 123" from line 1 (else `S/N`) and line 2 as the neighbourhood (else
  `-`); Mercado Pago accepts that.

### Done

- **The gem is pinned to a `main`-branch SHA, not a released version.** The
  last release (5.0.2) is from 2023 and predates Rails 8 and Solidus 4.7;
  `main` is actively maintained and CI-tested against Solidus v4.7 on Ruby
  3.4. Re-pin deliberately when updating — don't switch to the released gem
  thinking it's newer.
- **Payment method created by seed** (`db/seeds/payment_methods.rb`), not the
  admin UI, so every environment gets the same record reproducibly. The class
  is `SolidusStripe::PaymentMethod` (the v5 rewrite), *not* the v4-era
  `Spree::PaymentMethod::StripePaymentIntents` an older plan mentioned.
  `auto_capture` is **off**: the card is authorized at checkout and captured
  when the order ships, so we never charge for stock we can't send.
- **Live accounts reject `payment_method_types`.** solidus_stripe sends it
  with every PaymentIntent; Stripe accounts created from late 2026 refuse it
  next to a customer and a PaymentMethod, which 500'd the confirm step on the
  live account (2026-11-20). `app/overrides/stripe_intent_without_payment_method_types.rb`
  drops it (types still default to `["card"]` on the pinned 2022-11-15 API).
- **3D Secure is requested on every card payment** while the store is new
  (`STRIPE_REQUEST_THREE_D_SECURE: any` in `config/deploy.yml`; default
  `automatic`). The first live purchase was declined by the issuer
  (`do_not_honor`, Stripe risk "normal") — typical for a merchant with no
  history. With `any` the bank still picks frictionless or a challenge (app
  confirmation, SMS), and authenticated payments move fraud liability to it.
  No extra fee on Stripe's standard Brazilian pricing (custom pricing pays per
  attempt). Flip to `automatic` and redeploy once declines settle down.
- **Secrets never touch the database.** The payment method's
  `preference_source` points at the `solidus_stripe_env_credentials` static
  preference registered in `config/initializers/solidus_stripe.rb`. That
  initializer reads Rails encrypted credentials first and falls back to ENV
  (`SOLIDUS_STRIPE_API_KEY`, `_PUBLISHABLE_KEY`, `_WEBHOOK_SIGNING_SECRET`).
  Same seeded row works in test and live mode; rotating a key changes no row.
  With neither source configured the seed skips the payment method entirely
  rather than creating one that can't transact — that's the state of a fresh
  clone, and it's why checkout shows no Stripe option out of the box.
- **Storefront integration is hand-wired, not generated.** `bin/rails
  generate solidus_stripe:install` was run with `--no-storefront`: its
  storefront step injects into asset files this app names differently. The
  partials, both Stimulus controllers, the vendored `@stripe/stripe-js` and
  the CSS were copied and adapted by hand (see the commit). Re-running the
  generator with storefront enabled will fail; redo it by hand.
- **Webhooks are processed asynchronously and exactly once.** See below.

### Webhooks — the part that deviates most from upstream

Upstream's `SolidusStripe::WebhooksController#create` verifies the signature
and then publishes to `Spree::Bus` **inline**, so the payment state transition
runs while Stripe waits on the HTTP response — and a slow or timed-out
response makes Stripe redeliver and run it again.

`app/overrides/stripe_webhooks_async_processing.rb` replaces the publish with
an enqueue:

- Signature verification stays in the request. An unverifiable event must
  still be rejected with a 400, and Stripe's signature tolerance is measured
  against delivery time, not against whenever a worker picks the job up.
- `ProcessStripeWebhookEventJob` re-publishes to `Spree::Bus` from the
  background, so solidus_stripe's own subscribers keep handling the event
  unchanged — only *when* they run moves.
- Idempotency is a **database guarantee**, not a check-then-act: each delivery
  claims a row in `stripe_webhook_events` (unique index on the Stripe event
  id) and the transition runs inside that row's lock. This covers duplicate
  *and* concurrent delivery — without it a redelivered `charge.refunded` can
  race past `RefundsSynchronizer`'s "already synced?" check and create the
  same `Spree::Refund` twice. A job that raises leaves `processed_at` unset
  and is retried (`retry_on`, up to 10 attempts with growing waits): Stripe
  already has its 200 and never redelivers, so the retry is the only second
  chance. An event whose payment method was deleted is dropped, not retried.

Registering the endpoint with Stripe is still to do: production URL is
`/solidus_stripe/live/webhooks`, everywhere else `/solidus_stripe/test/webhooks`
(the slug comes from the key prefix). Locally, forward with
`stripe listen --events payment_intent.succeeded,payment_intent.payment_failed,payment_intent.canceled,charge.refunded --forward-to http://localhost:3000/solidus_stripe/test/webhooks`
— current Stripe CLIs refuse to run without `--events`, and those four are the
only ones solidus_stripe subscribes to. Subscribe the production endpoint to
the same four.

### Not started

- An automated system spec for the card checkout. The flow itself was
  verified by hand against a Stripe sandbox; a spec that repeats it would
  call Stripe's real test API, so it needs test keys as CI secrets. Test cards
  that cover the interesting paths: `4242 4242 4242 4242` (approved),
  `4000 0000 0000 0002` (refused), `4000 0000 0000 9995` (insufficient funds),
  `4000 0025 0000 3155` (3D Secure challenge).
- Registering the Mercado Pago webhook (application panel → Webhooks, topic
  "Order", URL `https://<domain>/webhooks/mercado_pago`) and putting the
  generated secret in `MERCADOPAGO_WEBHOOK_SECRET` / credentials. Until then
  every notification is rejected with a 401 and only the 15-minute sweep
  syncs payments.
- **Revisit only if data justifies it:** if Stripe's BR card fees become a
  real problem, Mercado Pago can take cards too — the client, webhook and
  sync are already in place.

### Orders: who can see them, and refunds

- **An order with an owner is visible only to that owner and to admins.**
  Solidus's `DefaultCustomer` lets anyone with the order's guest token open
  it, even when it belongs to an account — and the token travels in URLs
  (`/orders/:number/token/:token`). `app/models/order_ownership_ability.rb`
  (registered in `config/initializers/spree.rb`) adds a `cannot` for owned
  orders that aren't the viewer's; the token still opens guest orders, which
  is what it's for. Admins are exempted explicitly: extension abilities merge
  after role permission sets, so the `cannot` would beat `can :manage, :all`.
- **Refunded orders say so.** Solidus has no refunded state — a refund lowers
  `payment_total`, so a fully refunded order reads as "balance due".
  `Spree::Order#refund_status` (`app/overrides/order_refund_status.rb`:
  `:refunded` / `:partially_refunded`, against what completed payments
  collected) drives the order page's title and notice and a badge in the
  account's order list.
- **The customer gets an email for every refund that went through**
  (`RefundMailer`, triggered by `app/overrides/refund_customer_notification.rb`
  when a refund gets its gateway `transaction_id`): admin refunds, a paid
  order's cancellation, and refunds made in Stripe's dashboard (synced by
  `charge.refunded`). Not for a gateway-rejected refund, and not for a
  return's refund, which already gets Spree's reimbursement email.
- **The store gets an email when an order's payment is approved**
  (`MerchantMailer`, to `contato@ocico.store`, Reply-To the customer): what
  to pack, where to send it, a link to the order in the admin. Once per
  order, from one of two places: a card is authorized before Solidus
  completes the order, so `MerchantOrderPaidMailerSubscriber` sends it on
  `order_finalized`. For Pix/Boleto, completing the order only creates the
  charge, so the subscriber skips them and `MercadoPago::PaymentSynchronizer`
  sends it when it completes the payment. A card email reminds the store to
  capture the payment in the admin, because `auto_capture` is off and
  `auto_capture_on_dispatch` isn't set, so shipping doesn't capture it. A
  Stripe authorization expires after 7 days.
- **The customer's order confirmation waits for a Pix to be paid**
  (`OrderConfirmationMailerSubscriber`, replacing Solidus's subscriber): it's
  the only email that says the payment went through, so sending it at
  checkout was confusing. `MercadoPago::PaymentSynchronizer` sends it. Cards
  and Boleto still get it when the order completes.

## Freight (Fase 3 — Melhor Envio quotes in place)

Melhor Envio quotes Correios and Jadlog at checkout (`app/models/melhor_envio/`).
No maintained gem exists: `solidus_melhor_envio` was last released in 2023 and
its repository is gone. Correios directly stays out unless Melhor Envio proves
insufficient.

**How it fits Solidus.** One `Spree::ShippingMethod` per carrier service, each
with a `MelhorEnvio::ShippingCalculator` holding the service's Melhor Envio id
(1 PAC, 2 SEDEX, 3 Jadlog .Package, 17 Mini Envios, 31 Loggi Express, 34 Loggi
Ponto), seeded by
`db/seeds/shipping.rb`. Solidus asks each calculator separately;
`MelhorEnvio::Quote` makes **one** API call per package (CEPs + contents) and
caches it, so all the methods share it. A service that can't take the
shipment (route not served, over its declared-value or weight limit — Mini
Envios stops at R$100/300 g) answers `available? == false` and simply isn't
offered. Solidus pre-selects the cheapest.

**Fallback, so checkout never dead-ends.** "Entrega padrão" (R$20,
`MelhorEnvio::FallbackCalculator`, converted in place from the old provisional
flat rate) is offered *only* when the quote fails: timeout (3 s open / 6 s
read), dropped connection, error response, a response that can't be parsed
into prices, no token configured, or a stock location without a CEP. Freight
never turns the delivery step into a 500.
When the quote succeeds but no carrier serves the destination, nothing is
offered — a flat rate for a route nobody delivers to would sell something that
can't ship.

**Cache.** Its own in-process `MemoryStore`, not `Rails.cache` (test runs a
null store, and the quote must be shared within one estimate everywhere):
quotes with at least one price for 30 minutes; failures, and quotes in which
no carrier could take the shipment, for 1 minute — one estimate still doesn't
retry once per carrier, but "no carrier" (which can be a carrier-side outage)
doesn't dead-end checkout for that CEP for half an hour.

**What a quote is made of.**
- *From:* the stock location's CEP (admin → Estoque → Locais de estoque), the
  store's dispatch address. `db/seeds/shipping.rb` sets it to Canoas/RS
  (92020-300) only when it is blank, so a CEP entered in the admin wins; with
  none, every quote falls back.
- *To:* the order's shipping CEP.
- *Products:* one entry per variant with quantity; Melhor Envio packs them.
  Weight/dimensions come from `MelhorEnvio::PackageDimensions`: the variant's
  own `weight`/`height`/`width`/`depth` (entered in the admin **in kg and cm,
  packaging included**), then its master's, then a default by the product's
  "Tipo" taxon (a single card ships as a padded envelope at the Correios
  minimum, 16×11×2 cm/50 g; a booster box as 25×20×12 cm/1 kg). The defaults
  are estimates — weigh real products and enter them.
- *Shipping profiles* make that typing quicker. A `ShippingProfile` is a
  named weight/height/width/depth set, managed under Settings → Shipping →
  Shipping Profiles (`Spree::Admin::ShippingProfilesController`, a classic
  admin page). There is a tab for it in both admins: solidus_admin's through
  `app/overrides/solidus_admin_shipping_profiles_tab.rb`, the classic one
  through a Deface override. A dropdown above the measurement fields of the
  classic product form (shown only while the product has no variants) and of
  the variant form copies a profile's values in. The values are still saved on
  the variant, and freight never reads profiles, so editing or deleting a
  profile changes no product. `db/seeds/shipping.rb` creates the first set
  from the estimates above, and only when there are no profiles at all.
- *Declared value* (`insurance_value`): each item's price. It's what the
  carrier insures and what caps the services that can take it.

**Delivery time.** `spree_shipping_rates` gained `min/max_delivery_days`,
filled by `app/overrides/shipping_rate_delivery_days.rb` for calculators that
know one, and shown at the delivery step ("Entrega em 5 a 7 dias úteis").
Melhor Envio's `custom_*` values already include any extra days configured in
the Melhor Envio account (e.g. handling time).

**Credentials.** `config/initializers/melhor_envio.rb`: encrypted credentials
first (`melhor_envio: token/sandbox/contact_email`), then ENV
(`MELHOR_ENVIO_TOKEN`, `MELHOR_ENVIO_SANDBOX`, `MELHOR_ENVIO_CONTACT_EMAIL`).
The token is a personal access token from the Melhor Envio panel and only works
in the environment it came from; `sandbox` defaults to on outside production.
The contact email goes in the User-Agent, which Melhor Envio requires.

**Not done yet:** buying labels after payment (Melhor Envio's cart →
checkout → generate → print flow) and tracking — today the owner buys labels in
the Melhor Envio panel.

## Sacolinha — pay for the items now, one freight for many purchases later

Owner's spec, 2026-12-22. A customer can pay for a purchase's items only and
leave them held in the store; later, on `/sacolinha`, they pick held items
from any of their purchases and pay **one** freight to receive them together.
Held items are kept 60 days from payment confirmation; whatever hasn't
shipped by then goes back to stock and is refunded in full, with an email a
week before. Code: `app/models/sacolinha.rb` (start there) and
`app/models/sacolinha/`. All of it maps onto Solidus's own orders, shipments,
payments and refunds — no parallel payment or stock path.

**Held purchase = an ordinary order shipped with "Guardar na Sacolinha".**
That is a `Spree::ShippingMethod` whose calculator is
`Sacolinha::HoldCalculator` (R$ 0, offered only to logged-in customers and
never on a dispatch), found by calculator, not name. Completing the order
takes the stock like any order; it just isn't shipped
(`Spree::Order#sacolinha_hold?`, scope `sacolinha_holds`). Two ways in, both
with a round "?" (`shared/sacolinha/_help`, `help_tooltip_controller.js`)
explaining the 60 days, the refund and the reminder:

- the cart's **"Adicionar itens à Sacolinha"** (guests are sent to log in):
  remembered per order in the session (`SacolinhaHoldRequest`), it hides the
  delivery address (billing only) and skips the delivery step by selecting
  the hold rate itself (`Sacolinha::RateChoice`);
- **"Guardar na Sacolinha"** at the delivery step, listed last and apart from
  the freights. `Sacolinha::ShippingRateSelector` (Solidus's
  `shipping_rate_selector_class`) never pre-selects it — sorted by price it
  would otherwise be the default.

Card payments are only authorized at checkout and captured by hand on
shipping, and a Stripe authorization dies in 7 days, so **a held purchase's
card is captured at once** (`SacolinhaSubscriber` on `order_finalized` →
`Sacolinha::CapturePaymentsJob`; owner's call). The 60 days start when the
order becomes paid (`spree_orders.sacolinha_held_until`, set on
`order_recalculated`): the capture for a card, Mercado Pago's confirmation for
Pix/Boleto. The store's paid email says "guardar, não enviar".

**`/sacolinha`** (`SacolinhasController`, bag icon `ri-shopping-bag-line`
between cart and account — the project has no Lucide): a white section per
purchase (`Sacolinha::Bag` decides what's listed and whether it can be
picked: awaiting payment, in a dispatch awaiting freight, past its deadline),
a checkbox per item and per purchase, "Adicionar todos", and an order summary
that follows the picks (`sacolinha_controller.js`). The summary prices the
freight for the picked items and a CEP (`Sacolinha::FreightEstimate`), with
the same Melhor Envio request — hence the same cached quote — the checkout
makes later (`MelhorEnvio::Quote.for_items`). A click on an item opens a
`<dialog>` whose Turbo frame loads `#item`: photos (`photo_carousel_controller.js`),
options, properties, description; nothing to buy.

**A dispatch is an order too** (`spree_orders.sacolinha_dispatch`,
`Sacolinha::Dispatch`, created by `SacolinhaDispatchesController`): its
`sacolinha_dispatch_items` are the held line items it ships, its total is the
freight. Two things about it look odd and are load-bearing:

- **Its only line item is a hidden placeholder** (`Sacolinha::Setup.dispatch_variant`,
  "Envio da Sacolinha", R$ 0, untracked stock, never available). Solidus only
  checks out an order with a line item, and the held items can't be line
  items again: their stock is already taken by their own orders, so a second
  line would need it twice. The Melhor Envio quote of a dispatch's package
  uses the held items instead (`Quote.package_items`), and every view and
  email lists `Spree::Order#displayed_line_items` — the held items, each
  "pago no pedido R…". `app/views/spree/order_mailer/confirm_email.*` are
  copies of solidus_core 4.7.5's for that: re-copy when bumping it.
- **It is checked out without touching the cart.** Solidus has one current
  order per visitor, and checkout, payment and Stripe's 3D Secure return
  (`SolidusStripe::IntentsController#after_confirmation`) all act on it. While
  a dispatch's id is in the session, `SacolinhaDispatchCheckout` answers
  `current_order` with it — in the checkout controllers and, through
  `app/overrides/solidus_stripe_sacolinha_dispatch.rb`, Stripe's. The cart
  still sees the cart: a dispatch is `frontend_viewable: false`, and Solidus
  looks up (and merges on login) carts among frontend-viewable orders only.
  Heading to checkout from the cart forgets the dispatch.

The checkout pre-fills the shipping CEP priced on `/sacolinha` (the CEP lookup
fills the rest) and skips the delivery step with the freight picked there,
unless the address ends up at another CEP. Right before completing — before
any payment is processed — `validate_line_item_availability` re-checks every
held item under a row lock, the same lock expiry takes, so two dispatches (or
a dispatch and the expiry) can't both take one item.

**Shipping it.** solidus_admin 0.5 has no shipments screen: its order list
opens the classic order page, so that is where the Sacolinha shows
(`app/overrides/admin_order_sacolinha_panel.rb`): a held purchase says not to
ship it and what became of each item; a dispatch lists what to pack and from
which orders. Shipping the dispatch (the usual "Ship") ships the held units in
their own orders too, in one carton with the dispatch's address and tracking
number and no extra email (`Sacolinha::Dispatch.ship_held_items!`, on
`carton_shipped`). The freight itself follows the normal card rule:
authorized, captured by hand on shipping.

**The 60 days** (`Sacolinha::Expiry`, `Sacolinha::ExpiryJob` daily at 9:00
São Paulo, `config/recurring.yml`; in development `bin/rails sacolinha:expire`):
a reminder email 7 days before (once — `sacolinha_reminded_at`), and at the
deadline what's still held from a purchase goes back: its units are moved to
a shipment of their own and that shipment cancelled (restocks), the units
short-shipped (`Spree::OrderCancellations#short_ship`, which takes them off
the order total, promotions included), and the credit that leaves is
refunded to the payment under the reason "Sacolinha: prazo encerrado". That
reason skips `RefundMailer`: `SacolinhaMailer#expired_email` says it all, and
goes out before the refund is tried — a refused refund is retried on the next
run while the order still owes credit. Items in a dispatch still waiting for
its freight wait for it; if it's cancelled, the next run expires them.

**Setup**: the hold method and the placeholder are created by
`Sacolinha::Setup` — from the seed, and for existing databases from migration
`20261222120100_set_up_sacolinha` (production seeds only once).

**Not verified against real gateways**: paying a dispatch's freight with a
Stripe card was exercised through the views and the `current_order` hand-off
in specs, not against a Stripe sandbox; Pix/Boleto use the existing,
sandbox-verified path. A dispatch whose items are taken in the instant
between Stripe's confirmation and completion fails the re-check and leaves an
authorization that lapses in 7 days, uncaptured. A held purchase's own "Ship"
button is warned against in the panel, not disabled.

## Import duty / landed cost — the store pays it, so no checkout logic

**Decided by the owner on 2026-11-17:** the store imports its stock and pays the
import duty itself, then resells domestically. The customer pays the shelf
price plus freight and nothing else.

That **cancels the original plan** of an `ImportDutyRate` model and a per-item
`Spree::Adjustment` added at checkout — there is no duty in `order.total` to
calculate, show or refund. Don't build it unless the business model changes
to selling imports to order (customer as importer).

What the duty still affects is **cost**, hence margin:
- A variant's landed cost (purchase price + freight to Brazil + duty + fees,
  per unit, in BRL) goes in Solidus's native `Spree::Variant#cost_price`
  (`cost_currency` BRL). No new table.
- Pricing is the owner's call in the admin; the duty is already inside the
  price they set.
- Fase 4's reports compute margin as price − `cost_price`.
- `country_of_origin` on products stays: it documents where stock comes from,
  and a landed-cost helper (if one is ever wanted) would key on it.

## Two sign-ins: the store and the admin

Owner's call, 2026-12-23: being signed in to the store never signs anyone in
to `/admin`, nor the other way round. Upstream shares one session, so a
customer's account opened `/admin` already signed in, was refused every page
and couldn't reach the admin's login form either.

Accounts are still one table (`Spree::User`); what's separate is the Devise
scope: `:spree_user` in the store, `:spree_admin` in both admins, each with
its own session entry, "remember me" cookie, sign-out and page to return to.

- `AdminAuthentication` (`app/controllers/concerns/`) makes
  `spree_current_user` the admin's inside both admins;
  `app/overrides/admin_session.rb` prepends it. The admin's login form posts
  `spree_admin[...]` and refuses accounts without a role.
- `config/initializers/admin_session.rb` turns off solidus_auth_devise's admin
  routes (ours, same names, are in `config/routes.rb`) and limits its Warden
  hooks, which hand the visitor's cart to whoever signs in, to the store. It
  raises on boot if a gem update changes those hooks.
- `app/overrides/user_devise_scope.rb`: both scopes use the same class, so the
  record itself tells Devise which one it was loaded for.
- In the store, products not on sale yet can be previewed with either
  sign-in; seeing a customer's order page takes an admin account signed in to
  the store.
- In request specs: `sign_in(user)` for the store,
  `sign_in(admin, scope: :spree_admin)` for the admin.

## Admin & monetary flow (Fase 4 — not started)

**Native, build nothing:** order listing filtered by payment/shipment state,
capture/refund/void per order, `Spree::RefundReason`, store credits.

**Needs custom work:**
- Daily/monthly cash-flow dashboard (`Spree::Admin::CashFlowController`
  aggregating `Spree::Payment`/`Spree::Refund` by day/method).
- Margin report: revenue against landed cost (`Spree::Variant#cost_price`,
  which includes the import duty the store paid) per product/period.
- CSV export of both, reusing solidus_backend's existing order-export pattern.

Scope proportionally: "good-enough dashboards + CSV" for a single-owner store,
not a full BI system.

## Background jobs — Solid Queue (Fase 2+)

**Changed from the original plan, which called for Sidekiq + Redis.** The app
generated by `rails new` was already fully wired for Solid Queue — production
`queue_adapter`, a dedicated `queue` Postgres database, `config/recurring.yml`,
the Puma plugin behind `SOLID_QUEUE_IN_PUMA` — and nothing else in the app used
Redis. Adopting Sidekiq would have meant adding a datastore, a Kamal accessory
and a second process to run, to replace something already working. Redis has
since been removed from `docker-compose.yml` and `config/deploy.yml`.

Queues: `critical` (payment webhooks, order confirmation), `default` (Melhor
Envio label purchase post-payment, mailers), `low` (report/cache warmers).
`config/queue.yml` runs two workers: one on `[critical]` alone, one on
`["*"]`, so payment work never waits and no queue is ever left unpolled.
**`queues` must be a YAML list** — Solid Queue doesn't split a string on
commas. The earlier `"critical,*"` was one queue literally named that, so
production ran no background job at all (webhooks, mail, Mercado Pago sync)
from the first deploy until it was caught on 2026-11-20; the ~300 queued jobs
then drained in seconds. `spec/config/queue_spec.rb` guards both the shape and
that every job's queue has a worker. To check production:
`SolidQueue::ReadyExecution.count` should hover at 0.

No jobs dashboard is mounted yet. If one is wanted later, Mission Control —
Jobs is the Solid Queue equivalent of the Sidekiq Web UI the old plan
described, and belongs behind the same Devise admin auth.

## Testing strategy

RSpec + FactoryBot + `solidus_dev_support` (reuse Solidus's own factories —
don't reinvent them). Capybara for checkout system specs. WebMock/VCR so tests
**never** hit a real external API.

**Mandatory coverage before merge, once those phases start:**
1. Freight calculators (`app/models/melhor_envio/`) — done, see
   `spec/models/melhor_envio/`. (Import duty is no longer checkout logic: see
   "Import duty / landed cost".)
2. `app/overrides/**/payment_method/**` + webhooks — every state transition,
   idempotent duplicate-webhook handling. **Partly done:**
   `spec/requests/stripe_webhooks_spec.rb` (verify-in-request, work-in-job,
   400 on bad/stale signature) and
   `spec/jobs/process_stripe_webhook_event_job_spec.rb` (publishes, records,
   idempotent on redelivery, unprocessed after a raise). Still missing: the
   per-payment-method checkout system specs in item 5.
3. `app/overrides/**/shipping_calculator/**` — stubbed carrier responses,
   including the timeout/fallback path.
4. Anything touching `Spree::StockItem`/`Spree::StockLocation` — no
   overselling under concurrency.
5. One system spec per payment method (card, Pix, boleto): address → shipping
   → payment → confirmation, asserting the final `order.total`.

CI (GitHub Actions, `.github/workflows/ci.yml` running `bin/ci`) is the quality
gate — green is the practical substitute for manual line-by-line review of
agent-written code. It does **not** run the system specs; see the gotcha about
them for what that costs and what it would take to include them.

The system suite itself was cut down deliberately: the fifteen specs that
exercised solidus_starter_frontend's sample storefront were deleted rather than
repaired, because they test a catalogue this store doesn't have. The thirteen
covering cart, checkout, order and the money adjustments applied along the way
were kept and fixed. New specs for this store's own flows — condition filter,
the three navigation axes, Stripe checkout — are still to write.

## Deploy — Kamal 2, single VM (Fase 5 — in progress)

| Service | Role |
|---|---|
| `web` | Puma (store+admin+API), behind `kamal-proxy` (automatic Let's Encrypt TLS, zero-downtime deploys) |
| `db` (accessory) | Postgres 18, persistent volume, bound to `127.0.0.1` only |

No separate `worker` service: Solid Queue's supervisor runs inside Puma via
`SOLID_QUEUE_IN_PUMA`. Split jobs onto their own machine before adding a
second web server, not before.

**Server:** Oracle Cloud Always Free, `VM.Standard.A1.Flex` (2 OCPU / 12 GB,
**ARM64**), Ubuntu 24.04, São Paulo, `147.15.64.249` (a *reserved* public IP,
`ocico-ip`, so it survives stopping the instance; DNS points here).
Scale vertically (the free tier allows up to 4 OCPU / 24 GB) before going
multi-server. How it was prepared, by hand, once:

- **Oracle's Ubuntu image ships an iptables firewall that rejects everything
  but SSH**, independent of the VCN Security List (which also had to allow
  TCP 80/443). `/etc/iptables/rules.v4` got an `INPUT` accept for 80/443 and
  lost its `FORWARD ... REJECT`, which would otherwise block container
  traffic. The untouched original is at `/etc/iptables/rules.v4.oracle-default`.
- **Docker installed from Docker's apt repo, `ubuntu` added to the `docker`
  group.** Kamal connects as `ubuntu` (Oracle images have no root login) and
  can't bootstrap Docker as a non-root user.
- **Images are built on the server itself** (`builder.remote` in
  `config/deploy.yml`): it's ARM, the dev machine is x86, and QEMU emulation
  is slow and fragile for native gems. Docker's remote builder uses the system
  ssh client, so the dev machine's `~/.ssh/config` maps the host to the
  `~/.ssh/ocico_deploy` key (`ssh ocico` works too).
- **The image is built from the working directory, not a git clone**
  (`builder.context: .`). The Vintage font and the collection sprites are
  git-ignored for licence reasons but must ship; a clone lacked them, which
  rendered headings in Modak and took `/colecoes` down with a 500 on the first
  deploy. So deploy from a clean tree — uncommitted edits ship too.
  `.dockerignore` keeps `.env`, `master.key`, logs and local builds out
  (verified inside the running container). Vintage's licence is personal-use
  only: a commercial licence from its author is needed for the live store.

- **The Sprockets manifest has a fixed name**
  (`config.assets.manifest` in `config/initializers/assets.rb`). Kamal's asset
  bridging (`asset_path`) copies the previous release's `public/assets` next
  to the new one so in-flight pages keep their files — and with Sprockets'
  default random manifest name that copy brought the *old* manifest too.
  Sprockets then read whichever it found first, and after a deploy pages
  linked the previous build's CSS and JS (2026-11-20: the new product gallery
  came out unstyled in production while fine locally). With one fixed name,
  each build overwrites it and the bridging `cp -rn` never clobbers it. If CSS
  in production ever looks older than the code, check which
  `tailwind-<digest>.css` the page links and whether it has the new classes.

**Secrets:** `RAILS_MASTER_KEY` comes from `config/master.key`; everything else
Kamal needs lives in the encrypted credentials under `kamal:` —
`postgres_password` (generated) and `registry_password` (a GitHub PAT with
`write:packages`, added by the owner). See `.kamal/secrets`.

**Production config** (`config/environments/production.rb`): SSL assumed and
forced (`/up` excluded so kamal-proxy's health check works over plain HTTP),
`config.hosts` limited to `APP_HOST` and its `www.`, mail links on
`https://APP_HOST`. Mail goes through SMTP when `smtp:` exists in the
credentials; until then nothing is sent. The store's `url` (seeded from
`APP_HOST`) is the host in password-reset links, so production needs
`db:seed` run with `APP_HOST` set — Kamal sets it on the container.

**Email on `ocico.store`** (DNS at Hostinger) is split in two:

- **`contato@ocico.store`** is a real mailbox on Hostinger Email (the domain's
  MX), used for customer contact and shown in the terms page.
- **`pedidos@ocico.store`** is send-only: the store's `mail_from_address`,
  sent through Brevo's SMTP relay (`smtp-relay.brevo.com`, credentials under
  `smtp:`). It has no mailbox, so every store email carries
  `Reply-To: contato@ocico.store`. `app/overrides/store_mailer_headers.rb`
  also adds the store name as the sender's display name (the admin field
  holds a bare address, and Brevo ignores its dashboard sender name for SMTP
  mail — inboxes showed "pedidos") and drops the store-name prefix Solidus
  puts on every subject.

DNS: one SPF record (`include:_spf.mail.hostinger.com`; Brevo doesn't ask
for SPF, and a domain may only have one `v=spf1` record, so merge rather than
add if that ever changes), Brevo's `brevo-code` TXT and DKIM CNAMEs
(`brevo1`/`brevo2._domainkey`), and DMARC `p=none` reporting to Brevo.
Before the domain existed the store sent as a gmail.com address through
Gmail's SMTP, because relays can't send *as* gmail.com (DMARC).

**Mail delivery is retried on network errors**
(`config/initializers/mail_delivery_retry.rb`). Rails runs
`ActionMailer::MailDeliveryJob` once, so on 2026-12-24 a single
`Net::OpenTimeout` to Brevo lost a Pix order's confirmation and the store's
paid email. Timeouts, refused/reset connections and SMTP 4xx now retry for
about four hours (10 attempts, polynomial back-off). Other errors, such as bad
credentials, still fail at once and stay in Solid Queue's failed executions.

**Seeding production.** `bin/docker-entrypoint` runs `db:prepare`, which seeds
on its own the first time it creates the database — with whatever the seed
does by default. That's how the first deploy (2026-11-18) briefly got
solidus_auth_devise's `admin@example.com` / `test123` and the sample catalog;
both were removed by hand minutes later, before any real data existed. Now
`db/seeds.rb` takes the production admin from the credentials (`admin.email`,
`admin.password`) and aborts without them, and the catalog seed skips the
sample products and their three old collections in production
(`SEED_SAMPLE_CATALOG=true` overrides). Re-running `db:seed` later is safe.

### Backups

Nightly, off the server and off Oracle, set up 2026-11-18 (`script/backup/`):

- **What:** `pg_dump -Fc` of the primary database (cache/queue/cable rebuild
  themselves) plus a tar of the Active Storage volume (admin-uploaded product
  images), in one archive.
- **Encrypted before upload** (gpg, AES-256, symmetric) — dumps hold customer
  personal data. The passphrase is `backup.encryption_passphrase` in the
  credentials, and the owner keeps a copy in a password manager: losing both
  it and `master.key` makes every backup unreadable.
- **Where:** Backblaze B2, private bucket `ocico-store-backups-k7q2`, with an
  application key scoped to that bucket only. Kept off Oracle on purpose, so
  an Always Free account problem can't take the backups with the server.
- **When / retention:** systemd timer at 04:00 America/Sao_Paulo
  (`ocico-backup.timer`, `Persistent=true`). `daily/` keeps 30 days;
  `monthly/` keeps the first backup of each month for a year. The bucket's
  lifecycle is "keep only the last version" and rclone hard-deletes, so
  expired files really go.
- **Alerting:** optional `backup.healthcheck_url` (healthchecks.io) — pinged
  on start/success/failure; a missed success emails the owner.
- **Install / update:** `script/backup/install` from the dev machine. It
  writes the root-only `/etc/ocico-backup/env` from the credentials (piped over
  ssh) and installs the scripts and timer. Re-run it after changing any
  `backup:` credential.
- **Restore drill:** `ssh ocico sudo ocico-restore-check [file]` downloads a
  backup, decrypts it and restores it into a throwaway Postgres container,
  printing row counts — first run passed on 2026-11-18. **Real recovery:**
  same download and decrypt, then stop the app (`bin/kamal app stop`),
  `pg_restore --clean --if-exists -d ocico_store_production` inside the db
  accessory, untar `storage.tar` into the `ocico_store_storage` volume, and
  `bin/kamal app boot`.
- Run on demand with `ssh ocico sudo systemctl start ocico-backup`; logs in
  `journalctl -u ocico-backup`.
- **Second layer, whole machine:** the boot volume has a custom OCI backup
  policy, `ocico-semanal` — incremental, Sundays 06:00 UTC, kept 28 days. Not
  Oracle's built-in Bronze/Silver/Gold: those keep monthly and yearly copies
  that overflow Always Free's 5 volume backups. These snapshots restore the
  server itself (OS, Docker, `/etc/ocico-backup`) quickly; the B2 dumps stay
  the source of truth for data, being nightly and off Oracle.

### A new work machine

The production server can't stand in for a work machine: its image has no
git history, no `config/master.key` file (the key is an environment
variable there), no `.env`, no Kamal config and no development gems. A new
machine starts from `git clone` plus what git doesn't carry, packed on the
current one into a single passphrase-encrypted file (gpg, AES-256):

- `script/workstation/pack [OUTPUT]` packs `config/master.key`, `.env`, the
  Vintage font and the collection sprites (git-ignored for licence reasons
  but shipped — a deploy without them breaks `/colecoes`), the deploy ssh key
  with its `Host ocico` block and Claude Code's notes for the project. It aborts
  without `master.key`.
- `script/workstation/unpack ARCHIVE` (from the new clone) puts each back
  and never overwrites what's already there. It also clones the photo
  cut-out tools next to the clone (`../tcg-card-cutout`, their own private
  repo `brandaochico/tcg-card-cutout` since 2026-12-20; before that they
  were a loose folder carried inside the archive).

Both stage files in RAM only (tmpfs), never on disk unencrypted. Keep the
passphrase in the password manager next to the backup one. Tested
2026-12-10 by packing, unpacking into a fresh clone with an empty home, and
comparing every file.

Still to do before go-live: live payment and freight credentials.

## Product images

- **Variants are always whole, fitted inside a square box** (`config.product_image_styles`;
  a plain "WxH" means `resize_to_fit` via
  `app/overrides/fit_product_image_styles.rb` — Solidus alone only knows
  crop-to-fill "^" and never-enlarge limit). Display sizes fit 600x600 (a
  portrait card comes out 429x600), thumbnails fit 300 and 120, the product
  page's `gallery` fits 1200 (shown at 600) and the magnifier's `zoom` goes up
  to 2200, never enlarged. The owner's rule (2026-11-20); an earlier version
  center-cropped to a full square, which cut the top and bottom off cards.
  Cards and the home banners show the 600 version;
  `small`/`mini` are for the gallery strip, cart and checkout. Home cards and
  the banner show a product's *first* (main) image — the starter theme used
  the second or last.
- **Home cards are a column**: the photo in the space above, the white
  name/button band below it — never laid over the photo, which would hide its
  bottom.
- **Format is kept**, so transparent PNGs stay transparent (and stay
  cut-outs, see below). Containers behind images are light
  (`bg-gray-50`, or the banner's color), never black — the featured card's old
  `bg-black` is what made a transparent PNG look black.
- **Every image sits in a square frame, and how depends on its kind**
  (`app/overrides/image_frame_fit.rb`): a PNG is a cut-out and is shown whole
  (`object-contain`, with room around it on listing cards); anything else —
  a JPEG straight from the camera — is a photo with its own background and
  fills the frame edge to edge (`object-cover`). The owner's call
  (2026-12-15), when photos on a white background replaced cut-outs: that
  background is never pure white, and letterboxed it read as a grey photo
  framed inside a light square. Photos are to be shot 1:1, so filling
  crops nothing; a 3:4 one loses a little top and bottom. The frames are
  squares of their own — listing and home cards used to be square overall,
  which left the photo area wider than tall, and the name band now sits
  below the square. The gallery tells each thumbnail its image's fit
  (`data-fit`), so switching between kinds switches the main image's; the
  banner's stacked copies of a photo are rounded squares. Singles must be
  uploaded as PNG (the card cut-out tool makes them): a card as a JPEG would
  have its top and bottom cut off. Cart and checkout thumbnails, small and
  padded, are unchanged.
- **Missing variant files heal themselves**
  (`app/overrides/self_healing_image_variants.rb`). Active Storage records a
  variant before uploading its file; a generation cut short (a big phone photo
  resized while a deploy stops the container) left a record with no file and
  a URL that 404'd forever. Now such a variant is dropped and regenerated
  when its link is next fetched (the hook is on `VariantWithRecord#processed`,
  which the proxy route runs).
- **Resized images keep image_processing 1.x's mild sharpen**
  (`app/overrides/vips_thumbnail_sharpen.rb`). image_processing 2.0 (taken
  for its security fixes, 2026-12-17) stopped sharpening by default; without
  the override, variants generated from then on came out softer than the ones
  already stored. With it, every format and resize the store uses comes out
  byte-identical to 1.x (compared on JPG, PNG with alpha, WebP and GIF), and
  the variation keys are unchanged, so nothing is regenerated. 2.x also no
  longer pulls in `ruby-vips`, which is now in the Gemfile, and blocks
  libvips loaders that aren't fuzz-tested (JPG/PNG/WebP/GIF all pass).
- **Variant tabs** (`products/_product_gallery`, Stimulus
  `variant_tabs_controller.js`): a product with two or more variants shows
  one folder-style tab per variant over the gallery, named by its option
  codes joined by " / " ("NM", "SP / JPN" — `Spree::Variant#tab_label`, in
  `app/overrides/variant_photos.rb`). Each tab has its own gallery
  (`products/_gallery_panel`): the product's own (master) photos belong to
  the *first* variant, every other variant shows only its own, and one with
  none yet shows the first variant's under a "fotos ilustrativas" note.
  Variant photos are uploaded and removed on the classic admin's variant
  form (`app/overrides/admin_variant_photos_field.rb`); the Images tab still
  works too. The tabs are also the only way to pick the variant to buy: a
  tab checks the hidden variant radio the add-to-cart form sends, and its
  change updates the price, the quantity counter's stock limit and the line
  under the price that spells the options out ("Condição: SP — Levemente
  Jogada", `cart_line_items/_variant_summary`). The starter theme's option
  selector (one clickable list per option type, styled only for options
  named Color or Size) and its `product_selection_component.js` were removed
  on 2026-12-16 (owner's call): with the tabs it was a second control for
  the same choice.
- **Product page gallery** (`products/_gallery_panel`, Stimulus
  `product_gallery_controller.js`): the selected image at up to 600px, every
  image of the variant (or product) as a thumbnail — a column on its left from lg up, a row
  below on phones, none at all for a single image — and a hover magnifier
  for mouse users only. The main image is its own `gallery` variant, made at
  1200px though shown at 600, so it stays sharp on high-density screens
  (phones have no magnifier; they pinch in the photo viewer, below). The
  magnifier paints the `zoom` variant — up to 2200px, never enlarged (`>`),
  about a card's full detail from a 50 MP photo — at one image pixel per
  screen pixel, or at 2x the stage when that is bigger. Owner's call
  (2026-12-08), after checking that a card's edge whitening, plain in the
  photo, was lost at the old 600/1200 sizes. Listing and home cards stay on
  the 600px `product` variant: many per page. The magnifier only turns on once its image is downloaded and decoded, fetched as soon
  as the photo shows, on mouse devices only: it used to open on hover and
  load then, magnifying an empty background for seconds (production,
  2026-12-10). It replaced the starter
  theme's `product.js` thumbnail code, which bound on `DOMContentLoaded` and
  died after Turbo navigations. `product.js` itself is gone: the variant price
  (under the name and on the add-to-cart button) follows the picked tab through
  `variant_price_controller.js` (2026-12-16).
  The cursor maps over the photo itself (a cut-out's box inside the stage, not
  the stage with its empty bands) with 20% slack at each edge
  (`ZOOM_SLACK`): the lens reaches a card's corner while the cursor is still
  well inside it. Mapping edge to edge over the stage took millimetre aim to
  see a corner (owner, 2026-12-16).
- **Photo viewer** (`products/_lightbox`, Stimulus `lightbox_controller.js`,
  owner's spec 2026-12-18): a click (or Enter) on the large photo opens that
  gallery's photos full screen, over the page darkened. It's a modal
  `<dialog>` (`showModal`), so the page behind is inert, focus stays inside
  and Esc closes it; `html.overflow-hidden` stops the page scrolling. The X,
  a click outside the photo or Esc closes it, the arrows at the sides go
  through the photos and hide at the first and last, and the gallery is left
  on the last photo seen. The photo is shown whole with no frame, so a cut-out
  floats over the dark. Desktop: a click on it zooms in at the magnifier's
  magnification, following the mouse over the whole screen (same 20% slack);
  another click zooms out. The mouse wheel zooms gradually, 1x to 6x (owner,
  2026-12-18); a trackpad's pinch arrives as the same wheel events, ctrlKey
  set, and zooms the photo rather than the page. Touch: pinch zooms the photo only (`touch-action:
  none` on the dialog keeps the browser from zooming the page), a finger drags
  a zoomed photo, double-tap zooms in or out, and a swipe on an unzoomed photo
  changes photos. It shows the `gallery` size at once and swaps in `zoom`
  once downloaded, preloading the neighbours'. Rendered once per page,
  whichever variant tab's gallery opens it (a `product-gallery:open` event).
- **Image links never expire** (`app/overrides/permanent_image_urls.rb`).
  Solidus returned the Disk service's signed URL, valid five minutes, and
  pages are fragment-cached with those links inside — so images on any cached
  page 404'd five minutes later. Links now go through Active Storage's proxy
  route (`/rails/active_storage/representations/proxy/…`), served with a
  forever cache header; a changed image gets a new variant key, so caching
  forever is safe.
- **Building an image link generates nothing**: the link is made from the
  unprocessed variant and the proxy route generates the file on its first
  request. Solidus generated it while rendering — and the API renders inside
  database transactions, where Active Storage defers the file's upload to the
  commit, by which time the generated file is closed. Changing the stock of a
  product whose image sizes didn't exist yet 500'd (`IOError: closed stream`,
  production 2026-12-10) — after the transaction had committed, so each
  "failed" save had in fact applied. `spec/requests/admin_stock_update_spec.rb`.
- **Product card caches carry the card's code digest**
  (`ProductCardComponent.cache_version`, in the keys of the products grid's
  and the home rows' fragment caches). Rails digests the views a template
  renders with `render "partial"`, not ViewComponent templates, so a changed
  card kept being served from cache: on 2026-12-15 the old markup outlived
  the CSS classes it relied on and every listing card showed up empty in
  production until `Rails.cache.clear`. A cache wrapped around another
  component needs the same treatment.
- **After changing a size**, old variants linger on disk. Purge them in
  production (they regenerate on demand; originals are untouched) and bust the
  fragment caches: `ActiveStorage::VariantRecord.find_each(&:destroy)` then
  `Spree::Product.find_each(&:touch)` — done once on 2026-11-20.

- **Photos arrive already cut out; the store never processes them.** The
  owner cuts each product out of its photo on their own machine (a
  background-removal model for sealed products, a colour-and-geometry script
  for cards on the green paper) and uploads the transparent PNG. Processing at
  upload was built and tried (2026-12-10) and deliberately dropped before
  reaching production — the owner's call: every result needs a human look
  first (the model sometimes drops whole white areas), and it kept a 170 MB
  model, an ONNX runtime and a 2 GB job out of the server. The tools live
  outside this repository. Upload PNGs, so transparency survives (variants
  keep the file's format).

## i18n

`pt-BR` is the default and only active locale. Never hardcode user-facing
strings — always go through `config/locales/pt-BR/*.yml`, split by domain
(`storefront.yml`, `checkout.yml`, `admin.yml`, `general.yml`,
`spree_overrides.yml` for gem-owned Solidus strings that need a Portuguese
override). See `config/application.rb` for the fallback wiring — pay attention
to the comment there, it documents a real gotcha (see "Environment gotchas"
below).

## Visual identity (storefront only — admin keeps Solidus's default skin)

- **Typography:** headings/product names → **Vintage** (dafont), the owner's
  pick, `--font-heading`. Two things about it are load-bearing and were decided
  with the tradeoffs on the table, not overlooked:

  - **Licence.** dafont distributes Vintage as free for *personal* use, and this
    is a commercial store. The owner chose it anyway, knowing that. What the
    repo does *not* do is redistribute it: the binary is gitignored, because
    this repo is public and publishing the file is a separate act from using it.
    Each machine places `app/assets/fonts/vintage/Vintage-Regular.ttf` by hand —
    see the README there.
  - **It doesn't cover Portuguese.** Vintage maps 134 characters and lacks
    `à â ã ç ê ô õ`, `À Â Ã Ê Ô Õ` and the em dash. It carries no tilde or
    circumflex mark either, so the missing glyphs can't be composed from what's
    in the file. Portuguese headings fall through per glyph to the next font in
    the stack.

  That is why **Modak** (Ek Type, OFL) stays in the tree as the fallback:
  `--font-heading: Vintage, Modak, Georgia, serif`. Modak is in the same
  register — heavy round display — so `Condição` mixes two display faces rather
  than a display face and a book serif, which is markedly less jarring (there's
  a rendered comparison in the commit that introduced it). Modak also means a
  fresh clone and CI, which have no Vintage binary, still render headings in a
  display face instead of Georgia.

  **Both faces are single-weight** — don't pair `font-heading` with
  `font-semibold`/`font-bold`, or the browser synthesises a fake bold on an
  already very heavy face.

  Descriptions/prices/specs → Compagnon (Velvetyne, OFL-style, commercial-safe,
  `--font-body`). General UI/footer → Courier Prime (Google Fonts, OFL,
  `--font-ui`). Font files live in `app/assets/fonts/`, one directory per
  family, each with its license file alongside.
- **Palette:** background `#f4eee8`, dark text `#151413`, accents yellow
  `#F5D463` / blue `#79C8E7` / pink `#FB7A98` (chosen as the primary CTA
  color) / green `#78E48C`. Pastel mood referencing the YouTube channel
  @Cactocoquetel. All defined as `@theme` vars in
  `app/assets/stylesheets/application.tailwind.css`.
- **Brand graphic motif:** logo/banner elements always tripled and stacked,
  offset by 13px on both X and Y axes, the copies behind the original, each
  with its own soft shadow. The header logo (`store-logo.png`) has it baked
  into the artwork; in CSS it's `.photo-stack` (the home banner's product
  photo, 13px, 2026-12-10) and `.sprite-stack` (the collection sprites, tuned
  down to 5px at their small size). A separate tool to help generate on-brand
  graphic assets is a deferred future idea, out of scope for this project.

## Environment gotchas (don't "fix" these back to the obvious approach)

A few things in this codebase look unusual and exist for specific, verified
reasons — worth understanding before changing them:

- **`bin/setup` copies a `libsass.<dlext>` file into `lib/sassc/`.** The
  `sassc` gem's FFI loader expects the compiled extension next to
  `lib/sassc/native.rb`, but Bundler's extension cache (used because gems are
  vendored into `vendor/bundle` via `bundle config set --local path`) builds it
  under `vendor/bundle/.../extensions/` instead. Without this copy, anything
  touching `solidus_backend`'s Sprockets/Sass admin assets fails to boot —
  a fresh clone dies at `bin/rails db:prepare` with a
  `Bundler::GemRequireError` on `sassc/libsass.so`. (This step was silently a
  no-op until 2026-09-25: it globbed the *destination file*, which by
  definition doesn't exist yet, so the copy never ran. It globs the
  destination directory now.)

- **If specs fail inside `stylesheet_link_tag "tailwind"` with an
  `ExecJS::RuntimeError`, the JS runtime is the problem, not the app.**
  Rendering the storefront layout in the test environment makes Sprockets
  reach for a JavaScript runtime, and ExecJS picks the first one it finds on
  `PATH` — which on a machine with a `proto`/`mise` shim is Bun. If no Bun
  version is pinned, that shim exits with
  `proto::detect::failed` and every page render 500s.

  It looks like flakiness because the compiled asset is cached: plain
  `bundle exec rspec` passes on a warm cache, and only fails after something
  rewrites `app/assets/builds/tailwind.css` — which `bin/ci` does in its
  "Build assets" step, so `bin/ci` fails and a bare spec run doesn't, and a
  different spec fails each time depending on which renders the layout first.
  Confirm with `bundle exec ruby -e 'require "execjs"; puts ExecJS.runtime.name'`
  and work around it with `EXECJS_RUNTIME=Node`. GitHub Actions is unaffected:
  no proto shim there, so ExecJS finds Node.

- **`@custom-variant dark (&:where(.dark, .dark *))` in the stylesheet is
  load-bearing.** The storefront's theme is class-based: an inline script in
  the layout reads `localStorage` and puts `light`/`dark` on `<html>`, and
  `theme_switcher_controller.js` flips it. Tailwind v4 defaults `dark:` to
  `@media (prefers-color-scheme: dark)` instead, and the v3 config that
  declared `darkMode: 'class'` was dropped in the v4 migration (2b09a98) with
  nothing replacing it — so for a while anyone on a dark-themed OS got a black
  storefront they could not turn off, and the toggle was inert because it only
  touched a class no rule matched. Don't remove that line, and don't "simplify"
  it back to the media query: the brand is a light one and the OS preference is
  deliberately not consulted.

- **`config/importmap.rb` is load-bearing; the storefront has two JS
  pipelines.** Sprockets (`javascript_include_tag 'solidus_starter_frontend'`)
  serves the legacy `utils`/`checkout`/`product` scripts; importmap +
  Propshaft serve everything under `app/javascript` — every Stimulus
  controller, including checkout payment and the Stripe ones. They're
  complementary, not alternatives. Without `config/importmap.rb` the map
  resolves to `{"imports":{}}` and *all* Stimulus controllers become dead code
  in the browser with no error anywhere in Rails. Assets under
  `vendor/javascript` (where `bin/importmap pin --download` puts packages)
  must also be declared in
  `app/assets/config/solidus_starter_frontend_manifest.js`, because
  sprockets-rails — not Propshaft — resolves the digest paths in this app.

- **Engine-copied migrations are excluded from rubocop** (`db/migrate/*.*.rb`
  in `.rubocop.yml`). Files named `<timestamp>_<name>.<engine>.rb` are verbatim
  copies made by `railties:install:migrations` and must stay byte-identical to
  the engine's own — same rationale as `db/schema.rb`.

- **`config/master.key` exists only on the owner's development machine.**
  It's gitignored (correctly), and it does decrypt `config/credentials.yml.enc`,
  which holds just `secret_key_base` (verified 2026-11-17; an earlier note here
  claimed the key was lost, which was wrong). Keep a copy in a password
  manager: losing it means production can no longer read its credentials.
  Kamal passes it as `RAILS_MASTER_KEY` (`.kamal/secrets`). Development and
  test take service keys from ENV (`.env`); production's live keys go into
  the encrypted credentials when they exist — every initializer reads
  credentials first, ENV second.
- **`config.assets.css_compressor = nil` in `config/application.rb`.**
  `sassc-rails` auto-sets this to `:sass` in any non-development environment,
  which makes Sprockets try to run our already-built Tailwind v4 CSS through
  the legacy libsass compressor — it can't parse modern CSS (range media
  queries, relative color syntax) and breaks every page in test/production.
- **`config/tailwind.config.js` doesn't exist — everything is in `@theme`
  blocks in `application.tailwind.css`.** `tailwindcss-ruby` only ships v4
  binaries now (no v3 release left on RubyGems), and this binary build can't
  load a JS config at all (tried both the `-c` CLI flag and the `@config`
  at-rule — both hit a "missing babel.cjs" bug). If you need new design tokens,
  add them as native `@theme` vars, not a JS config.
- **solidus_admin's CSS is built with Tailwind *v3*, not the v4 above.** Its
  stylesheet is a v3 JS-config preset with four plugins, which v4 ignores: the
  build "succeeded" while emitting ~15 KB of stray utilities, and the new admin
  rendered completely unstyled (fixed 2026-11-17). `lib/tasks/solidus_admin/tailwind.rake`
  therefore runs Tailwind's official v3.4.17 standalone CLI — pinned,
  SHA256-verified, downloaded once into `tmp/` (so the first build, locally,
  in CI and in the Docker image, needs network). Only the admin uses it; the
  storefront stays on v4. Don't point that task back at `Tailwindcss::Ruby`.
- **`bin/ci` explicitly runs `bin/rails tailwindcss:build` as its own step**
  rather than relying on whatever Rake-task enhancement builds it for local
  `bundle exec rspec` runs — that enhancement didn't fire reliably on a fresh
  CI checkout (`app/assets/builds/tailwind.css` is gitignored build output).
- **System specs (`spec/system/**`) are excluded from CI, but they do run.**
  The old claim that no browser driver was set up was wrong: the headless
  Chrome config in `spec/support/solidus_starter_frontend/capybara.rb` was
  complete all along. What actually stopped them was the ExecJS/Bun problem
  below, reached through their `before(:suite)` hook
  (`Rails.application.precompiled_assets`).

  Run them with `bundle exec rspec spec/system`. They take about seven minutes
  and four of them fail for reasons that predate the rescue (store-credit
  checkout, a `render_template` assertion that drifted from solidus_core 4.7.1,
  and two order-flow ones), so putting them in `bin/ci` means fixing those
  first. They are worth it: they caught two customer-visible bugs in one pass
  that manual checking had missed.

- **`CHROME_BIN` selects the browser Capybara drives.** Selenium takes the
  first Chrome on `PATH`, which fails with "session not created: This version
  of ChromeDriver only supports Chrome version N" on a machine whose
  chromedriver is ahead of its google-chrome. CI has a matched pair and needs
  nothing; locally, point it at the build your driver supports, e.g.
  `CHROME_BIN=/usr/bin/chromium`.
- **`config.i18n.fallbacks` is an explicit hash (`{"pt-BR" => [:en]}`), not
  `true`.** `true` would fall back to `default_locale`, which *is* pt-BR here
  — a no-op. Also, `Spree.i18n_available_locales` (solidus_core) filters
  `I18n.available_locales` down to whichever locales have a translation for
  `spree.i18n.this_file_language` — that key is set in
  `config/locales/pt-BR/general.yml` and is load-bearing, not decorative:
  without it, Solidus's own `set_user_language` before_action silently drops
  pt-BR and `I18n.locale` reads back inconsistently.
- **One pending spec**: `spec/requests/checkouts_spec.rb`'s GatewayError test
  is marked `pending`. The mocked `Spree::OrderUpdater` call sequence it
  expects doesn't match solidus_core 4.7.1's actual `Spree::Order#complete`
  internals (version drift from whatever Solidus release
  `solidus_starter_frontend` was authored against). Revisit once Fase 2/3
  build real payment/checkout system specs.
- **Local dev requires `libvips`** (system package, not a gem) for Solidus's
  image variant styles. If image rendering 500s locally with an
  `ImageProcessing::Error` or a glibc version mismatch from `vips
  --version`, that's a system package problem, not application code.
- **Mercado Pago sandbox uses `APP_USR-...` credentials, not `TEST-...`.**
  The Orders API rejects the classic test credentials ("Test credentials are
  not supported, use test users with production credentials"). Create a
  *test seller account* in the application panel, log in as it, create an
  application there, and use that application's **production** credentials —
  they only move fake money. Order ids in sandbox start with `ORDTST`.
  A payer first name of `APRO` makes a sandbox Pix approve itself within
  seconds; the sandbox also rejects a payer email that belongs to a real
  Mercado Pago account (`MERCADOPAGO_TEST_PAYER_EMAIL` overrides it — never
  set it in production).
- **Pix/Boleto payments don't sync by themselves in development.** Dev runs
  Active Job's async adapter, so the 15-minute sweep (Solid Queue recurring,
  production only) never runs, and the webhook needs a public URL. After
  paying in the sandbox, sync by hand:
  `bin/rails mercado_pago:sync` (it runs the syncs inline — enqueueing from
  `bin/rails runner` does nothing, the process exits before async jobs run).
- **Every custom field an admin form saves must be permitted by hand.**
  Since solidus_backend 4.7.4 and solidus_admin 0.5, both admins' controllers
  permit a fixed list of params (until then, product, variant and resource
  forms permitted everything), and a param missing from the list is dropped
  with only an "Unpermitted parameter" line in the log — the form says
  "successfully updated" and nothing changed. The classic admin reads
  `Spree::PermittedAttributes` (extended in `product_home_featured.rb`,
  `product_home_banner.rb`, `variant_photos.rb`); our own classic screens
  define `permitted_resource_params`; solidus_admin's product page goes
  through `app/overrides/solidus_admin_product_params.rb`.
- **solidus_admin's product listing searches by ids.** Its search (name or
  SKU) and option filters join the variants, and since 0.5 the controller
  asks for `distinct: false`, so a product came back once per matching
  variant. `app/overrides/solidus_admin_product_search.rb` turns the search
  into a subquery of ids; ordering, pagination and preloading stay outside.
- **Which admin saves a form is decided by the route, not by the page the
  form is on.** `config/routes.rb` sends `/admin/...` to solidus_admin unless
  the `solidus_admin` cookie (set by the switch in both admins) or the
  request's own `solidus_admin` param is `false`. The product edit page is
  the classic admin's either way (solidus_admin's is an alpha feature, off),
  but its `PATCH /admin/products/:id` used to reach solidus_admin's
  controller — harmless until solidus_admin 0.5 narrowed what it permits:
  from the 2026-12-17 deploy until the fix the same day, a product's option
  types, categories, main category, measurements and inventory tracking
  could not be changed (no error shown). That PATCH now always goes to the
  classic controller while the alpha flag is off
  (`spec/requests/admin_product_update_spec.rb`). If solidus_admin's own
  product page is ever turned on, revisit this.

## Phase status

- ✅ **Fase 0 — Foundation.** Rails 8 + Solidus 4.7.1 + starter frontend
  installed, Postgres via Docker locally, RSpec/FactoryBot/CI working,
  Kamal config scaffolded (not yet deployed anywhere real), brand fonts
  installed, repo public on GitHub with CI green.
- ✅ **Fase 1 — Catalog & visual identity.** Tailwind migrated to native
  `@theme` (v4), ocico store palette/fonts applied across storefront, Solidus
  community branding removed, catalog data model seeded (option
  types/properties/Set taxonomy/8 sample products), Set-based nav and a new
  condition filter implemented, currency fixed to BRL throughout.

  **Re-verified in a browser afterwards, and it did not hold up the first
  time.** The phase had been signed off while every Stimulus controller was
  dead in the browser (see the importmap gotcha), so a lot of it had never
  actually run. The sweep found and fixed: dark mode ignoring its own toggle;
  headings rendering in Tailwind's default serif rather than the brand face;
  `text-h2.5`, `text-body-20`, `text-body-2xs` and `lg:grid-container` silently
  generating no rule at all (the home page's call-to-action headline was
  rendering at 16px); Tailwind classes sitting in a `style` attribute; two
  dark-mode contrast bugs; the accent colour still being Tailwind red rather
  than the brand pink, with the CTA failing WCAG AA at 2.52:1; and 92 gem
  translation keys plus 10 hardcoded strings still in English.

  The lesson worth carrying: "the CSS is written" and "the page looks right"
  are different claims, and only the second one matters. Check the second.

  **Then reopened again** to rebuild the catalog around three axes instead of
  one — see "Data model" and "Storefront navigation". The old single "Set"
  taxonomy is gone, the `language` option type with it, and the search sidebar
  filters by country, type and collection. The eight sample products and the
  three collections they belong to are still demo data.
- 🟡 **Fase 2 — Checkout & payment (in progress).**
  Done: `solidus_stripe` installed (pinned to a `main` SHA) and mounted,
  storefront checkout UI hand-wired, payment method seeded with
  authorize-then-capture, webhook processing moved off the request into
  `ProcessStripeWebhookEventJob` with exactly-once delivery guaranteed by a
  unique index, request + job specs green.
  Pix and Boleto via Mercado Pago (see "Payment"): charge on order
  completion, QR code / boleto on the order page, HMAC-verified webhook +
  15-minute sweep syncing payment state, stock released on expiry, partial
  refunds — verified end to end against the sandbox.
  Cards on Stripe verified end to end against a Stripe sandbox (2026-11-17):
  authorize at checkout, capture, partial refund, refusals (generic,
  insufficient funds) and a 3D Secure challenge, with `payment_intent.*` and
  `charge.refunded` webhooks forwarded by `stripe listen` and each processed
  once. Stripe.js runs with the store's locale on both the payment and the
  confirm page, so the card form and refusal messages are in Portuguese.
  Left: registering both webhook endpoints in production (Stripe dashboard,
  Mercado Pago panel), and an automated system spec that pays with Stripe
  (needs test keys available to CI).
- ✅ **Fase 3 — Freight (import duty dropped from checkout).** Melhor Envio
  quotes per carrier with delivery times and a fallback flat rate (see
  "Freight"), verified against the Melhor Envio sandbox on 2026-11-17 (four
  carriers with prices and delivery times; a remote CEP and an R$899,90 card
  correctly leave only PAC and SEDEX), quoting from the store's dispatch CEP
  in Canoas/RS (seeded). The store pays import duty itself, so there is no
  duty calculation at checkout (see "Import duty / landed cost"). Deferred:
  buying labels through the API (labels are bought in the Melhor Envio panel
  for now).
- ⬜ **Fase 4 — Admin & monetary reporting.** Cash-flow dashboard, margin
  report against landed cost (`cost_price`), CSV exports.
- ⬜ **Fase 5 — Production deploy.** Real Kamal deploy, domain, TLS, backups,
  load test, real-money validation transaction per payment method.
- ⬜ **Fase 6+ (post-launch, data-driven).** Custom Pagar.me/Mercado Pago
  gateway only if justified by real fee/volume data; graded-card (PSA/BGS)
  variants; marketplace integrations; the deferred brand-asset-generation
  tool idea.
