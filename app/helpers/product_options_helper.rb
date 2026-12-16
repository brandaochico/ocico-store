# frozen_string_literal: true

module ProductOptionsHelper
  def product_variants_with_options(product)
    product.variants_and_option_values_for(current_pricing_options)
  end

  # The variant selected when the product page loads (the first tab), or the
  # master for a product without variants: its price is the one shown until
  # another tab is picked (variant_price_controller.js).
  def default_variant(product)
    product_variants_with_options(product).first || product.master
  end

  # Option type name => the value's full name ("condition" => "NM — Near
  # Mint"), in option type order, plus "origin" => the country its language
  # maps to (LanguageOrigins), when it does: the variant summary under the
  # product's price (cart_line_items/_variant_summary) shows the selected
  # variant's.
  def variant_option_presentations(variant)
    presentations = variant.option_values.sort_by { |value| [ value.option_type.position, value.option_type.id ] }
                           .to_h { |value| [ value.option_type.name, value.presentation ] }
    origin = variant.origin_taxon
    origin ? presentations.merge(ORIGIN_KEY => origin.name) : presentations
  end

  ORIGIN_KEY = "origin"
end
