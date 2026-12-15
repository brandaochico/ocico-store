# frozen_string_literal: true

namespace :collections do
  # One-off: collection sprites used to be loose files in
  # app/assets/images/collections, matched to collections by slug in code. They
  # are now uploaded per collection in the admin (Products → Collections). This
  # attaches whichever of those old files this machine has, with their
  # credits, to the collection they belonged to — skipping any collection that
  # already has a sprite, so it's safe to re-run and never overwrites an
  # upload. Run it where the files are, e.g. `bin/rails collections:import_sprites`.
  desc "Attach the old app/assets/images/collections sprites to their collections"
  task import_sprites: :environment do
    gsc = "Pokémon GSC Essencials"
    sprites = {
      "gem-pack-vol-6" => [ gsc, nil ],
      "storm-emeralda" => [ "PokéAPI", "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/versions/generation-v/black-white/10079.png" ],
      "pitch-black" => [ "kiriaura", "https://www.deviantart.com/kiriaura/art/Mega-Darkrai-Sprite-1274165733" ],
      "terastal-gathering" => [ gsc, nil ],
      "stellar-crystal" => [ gsc, nil ],
      "perfect-order" => [ "kiriaura", "https://www.deviantart.com/kiriaura/art/Mega-Zygarde-Sprite-1255400241" ],
      "ascended-heroes" => [ "kiriaura", "https://www.deviantart.com/kiriaura/art/Mega-Dragonite-Sprite-1221861010" ],
      "phantasmal-flames" => [ "Eli-eli76", "https://www.deviantart.com/eli-eli76/art/Mega-Charizard-X-(GSC-Style)-790800391" ],
      "mega-symphonia" => [ "ocico", nil ],
      "destined-rivals" => [ gsc, nil ],
      "151" => [ gsc, nil ],
      "obsidian-flames" => [ gsc, nil ],
      "paldea-evolved" => [ gsc, nil ]
    }
    dir = Rails.root.join("app/assets/images/collections")

    Spree::Taxon.collections.find_each do |collection|
      slug = collection.permalink.split("/").last
      credit_name, credit_url = sprites[slug]
      file = dir.join("#{slug}.png")

      if collection.sprite.attached?
        puts "#{collection.name}: already has a sprite, skipped"
      elsif credit_name.nil? || !file.exist?
        puts "#{collection.name}: no file at #{file.relative_path_from(Rails.root)}, skipped"
      else
        collection.sprite.attach(io: file.open, filename: file.basename.to_s, content_type: "image/png")
        collection.update!(sprite_credit_name: credit_name, sprite_credit_url: credit_url)
        puts "#{collection.name}: attached #{file.basename}"
      end
    end
  end
end
