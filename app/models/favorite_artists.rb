# frozen_string_literal: true

# The illustrators the store started its Artist table with (the owner's
# favourites, spelled exactly as the owner wrote them), shared by
# db/seeds/catalog.rb and the migration that created the table. From then on
# the list lives in the database and is edited in the admin (Products →
# Artists), so this is only the starting point, not a source of truth.
module FavoriteArtists
  NAMES = [
    "Tetsu Kayama", "Tomokazu Komiya", "Shinji Kanda", "Miki Tanaka", "OKUBO", "OKACHEKE",
    "HYOGONOSUKE", "Oswaldo KATO", "Yuka Morii", "Sachiko Adachi", "Eri Yamaki", "Mori Yuu",
    "Kedamahadaitai Yawarakai", "Nakamura Ippan", "Shinya Komatsu", "Gapao", "Yukiko Baba", "sowsow",
    "Gemi", "Hajime Kusajima", "Asako Ito", "Kurata So", "takashi shiraishi", "Sumiyoshi Kizuki",
    "IKEDA Saki", "OOYAMA", "kamonabe", "Aya Kusube", "Shibuzoh.", "tayu"
  ].freeze
end
