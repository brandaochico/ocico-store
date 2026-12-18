# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

RSpec.describe TaxonFiltersHelper, type: :helper do
  subject(:filters) { applicable_filters_for(nil) }

  def filter_names(filters)
    filters.map { |filter| filter[:name] }
  end

  def labels_of(filters, name)
    filters.find { |filter| filter[:name] == name }&.dig(:labels)&.map(&:first)
  end

  describe "#applicable_filters_for" do
    # Each of the three navigation dimensions reads a taxonomy by name, so a
    # database without them yields no options at all.
    context "when no taxonomy has been seeded" do
      it "offers only the filters that have something to offer" do
        expect(filter_names(filters)).not_to include(
          I18n.t("storefront.navigation.countries"),
          I18n.t("storefront.navigation.products"),
          I18n.t("storefront.navigation.collections")
        )
      end
    end

    context "with the navigation taxonomies seeded" do
      let(:taxons) do
        {
          "Origem" => [ "Japão 🇯🇵", "EUA 🇺🇸", "Brasil 🇧🇷" ],
          "Tipo" => [ "Booster Box", "Cartas Avulsas", "Blister" ],
          "Coleções" => [ "Destined Rivals", "Ascended Heroes", "Black Bolt" ]
        }.to_h do |taxonomy_name, taxon_names|
          taxonomy = Spree::Taxonomy.create!(name: taxonomy_name)
          [ taxonomy_name, taxon_names.to_h { |name| [ name, Spree::Taxon.create!(taxonomy:, parent: taxonomy.root, name:) ] } ]
        end
      end

      let(:japan) { taxons["Origem"]["Japão 🇯🇵"] }
      let(:brazil) { taxons["Origem"]["Brasil 🇧🇷"] }
      let(:singles) { taxons["Tipo"]["Cartas Avulsas"] }
      let(:destined_rivals) { taxons["Coleções"]["Destined Rivals"] }
      let(:ascended_heroes) { taxons["Coleções"]["Ascended Heroes"] }
      let(:black_bolt) { taxons["Coleções"]["Black Bolt"] }

      before do
        taxons
        create(:product, taxons: [ japan, destined_rivals ])
        create(:product, taxons: [ brazil, ascended_heroes ])
        create(:product, taxons: [ brazil, black_bolt ])
      end

      it "offers country, product type and collection, in that order" do
        expect(filter_names(filters).first(3)).to eq [
          I18n.t("storefront.navigation.countries"),
          I18n.t("storefront.navigation.products"),
          I18n.t("storefront.navigation.collections")
        ]
      end

      it "lists each section's options alphabetically" do
        expect(labels_of(filters, I18n.t("storefront.navigation.countries"))).to eq([ "Brasil 🇧🇷", "EUA 🇺🇸", "Japão 🇯🇵" ])
        expect(labels_of(filters, I18n.t("storefront.navigation.products"))).to eq([ "Blister", "Booster Box", "Cartas Avulsas" ])
        expect(labels_of(filters, I18n.t("storefront.navigation.collections"))).to eq([ "Ascended Heroes", "Black Bolt", "Destined Rivals" ])
      end

      it "lists conditions in their admin order, best to worst, not alphabetically" do
        condition = create(:option_type, name: "condition", presentation: "Condição")
        [ "M", "NM", "SP", "MP", "HP", "D" ].each_with_index do |code, position|
          create(:option_value, option_type: condition, name: code.downcase, presentation: code, position: position + 1)
        end

        expect(labels_of(filters, "Condição")).to eq([ "M", "NM", "SP", "MP", "HP", "D" ])
      end

      # Moved out of the box, to a place of its own on the page.
      it "does not offer the price range" do
        expect(filter_names(filters)).not_to include("Faixa de Preço")
      end

      # Solidus's brand_filter reads a "brand" property this catalog has no use
      # for, so it was dropped rather than left rendering an empty group.
      it "does not offer the brand filter" do
        expect(filter_names(filters)).not_to include("Brands")
      end

      describe "the product types" do
        it "aren't offered on a product type's own page" do
          boxes = taxons["Tipo"]["Booster Box"]

          expect(filter_names(applicable_filters_for(boxes))).not_to include(I18n.t("storefront.navigation.products"))
        end

        it "aren't offered on the singles page either" do
          expect(filter_names(applicable_filters_for(singles))).not_to include(I18n.t("storefront.navigation.products"))
        end

        it "are offered on other pages" do
          expect(filter_names(applicable_filters_for(japan))).to include(I18n.t("storefront.navigation.products"))
        end
      end

      describe "the countries" do
        it "aren't offered on a country's own page" do
          expect(filter_names(applicable_filters_for(japan))).not_to include(I18n.t("storefront.navigation.countries"))
        end

        it "are offered on other pages" do
          expect(filter_names(applicable_filters_for(destined_rivals))).to include(I18n.t("storefront.navigation.countries"))
        end
      end

      describe "the collections" do
        it "are only the ones the page's products belong to" do
          expect(labels_of(applicable_filters_for(brazil), I18n.t("storefront.navigation.collections")))
            .to eq([ "Ascended Heroes", "Black Bolt" ])
        end

        it "leave out products that aren't available" do
          create(:product, taxons: [ japan, black_bolt ], available_on: 1.day.from_now)

          expect(labels_of(applicable_filters_for(japan), I18n.t("storefront.navigation.collections")))
            .to eq([ "Destined Rivals" ])
        end

        it "aren't offered on a collection's own page" do
          expect(filter_names(applicable_filters_for(destined_rivals))).not_to include(I18n.t("storefront.navigation.collections"))
        end
      end

      describe "the artists" do
        before do
          [ "OKUBO", "kamonabe", "Asako Ito" ].each { |name| Artist.create!(name:) }
          create(:product, taxons: [ singles, destined_rivals ]).set_property(Artist::PROPERTY_NAME, "OKUBO")
          create(:product, taxons: [ singles, ascended_heroes ]).set_property(Artist::PROPERTY_NAME, "kamonabe")
          create(:product, taxons: [ singles ], available_on: 1.day.from_now).set_property(Artist::PROPERTY_NAME, "Asako Ito")
        end

        it "on the singles page are only the ones credited on a product it lists" do
          expect(labels_of(applicable_filters_for(singles), I18n.t("storefront.filters.artist"))).to eq([ "kamonabe", "OKUBO" ])
        end

        it "on a collection's page are only the ones credited in that collection" do
          expect(labels_of(applicable_filters_for(destined_rivals), I18n.t("storefront.filters.artist"))).to eq([ "OKUBO" ])
        end

        it "aren't offered when no product on the page is credited to one" do
          expect(filter_names(applicable_filters_for(black_bolt))).not_to include(I18n.t("storefront.filters.artist"))
        end
      end
    end
  end
end
