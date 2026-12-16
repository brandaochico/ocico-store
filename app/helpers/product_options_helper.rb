# frozen_string_literal: true

module ProductOptionsHelper
  def product_variants_with_options(product)
    product.variants_and_option_values_for(current_pricing_options)
  end

  # Option type name => the value's full name ("condition" => "NM — Near
  # Mint"), in option type order: the variant summary under the product's
  # price (cart_line_items/_variant_summary) shows the selected variant's.
  def variant_option_presentations(variant)
    variant.option_values.sort_by { |value| [ value.option_type.position, value.option_type.id ] }
           .to_h { |value| [ value.option_type.name, value.presentation ] }
  end
end
