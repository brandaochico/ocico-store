# frozen_string_literal: true

# The listings' price range: the slider and "Valor personalizado" under
# "Filtros"/"Ordenar" (shared/search/_price_range, price_range_controller.js),
# passed as ?preco_min=/preco_max= and applied by ProductsController#index
# and TaxonsController#show. Prices are the cards' (ProductSort.card_price).
#
# Either bound may be missing: no floor, or no ceiling — the slider's right
# end means "and above", so the page starts out listing everything.
module PriceRange
  MIN_PARAM = :preco_min
  MAX_PARAM = :preco_max

  # The slider's stops: every R$100 up to R$1.000, then every R$1.000 up to
  # R$10.000, all equally spaced along the slider.
  STEPS = ((0..1_000).step(100).to_a + (2_000..10_000).step(1_000).to_a).freeze

  module_function

  # { min:, max: } from the request, each a BigDecimal or nil. A ceiling at
  # or below the floor is dropped: the page never lets one through, so it
  # only comes from a hand-made URL.
  def from(params)
    min = bound(params[MIN_PARAM])
    max = bound(params[MAX_PARAM])
    max = nil if min && max && max <= min
    { min:, max: }
  end

  def apply(products, min:, max:)
    products = products.where("#{ProductSort.card_price} >= ?", min) if min
    products = products.where("#{ProductSort.card_price} <= ?", max) if max
    products
  end

  # As it goes in a URL: "300", "39.9" — no ".0" on whole amounts.
  def to_param(amount)
    amount.frac.zero? ? amount.to_i.to_s : amount.to_s("F")
  end

  def bound(value)
    amount = BigDecimal(value.to_s, exception: false)
    amount if amount&.finite? && amount.positive?
  end
end
