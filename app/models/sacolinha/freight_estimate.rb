# frozen_string_literal: true

module Sacolinha
  # The freight options for shipping some held items to a CEP, for the
  # Sacolinha's order summary — before any order exists. The same rules as
  # checkout's (Spree::Stock::Estimator with the Melhor Envio calculators):
  # each carrier service Melhor Envio prices, or the fallback flat rate when
  # it can't quote at all, cheapest first. The dispatch's checkout quotes the
  # same items again (the same cached quote) and holds the customer to the
  # method picked here.
  class FreightEstimate
    Rate = Data.define(:shipping_method, :cost, :min_days, :max_days) do
      def display_cost = Spree::Money.new(cost, currency: Spree::Config[:currency])
    end

    def initialize(line_items:, zipcode:)
      @line_items = line_items
      @zipcode = zipcode
    end

    def rates
      @rates ||= shipping_methods.filter_map { |method| rate_for(method) }.sort_by(&:cost)
    end

    private

    def rate_for(shipping_method)
      calculator = shipping_method.calculator

      case calculator
      when MelhorEnvio::ShippingCalculator
        found = quote.rate_for(calculator.preferred_service_id)
        Rate.new(shipping_method:, cost: found.price, min_days: found.min_days, max_days: found.max_days) if found
      when MelhorEnvio::FallbackCalculator
        Rate.new(shipping_method:, cost: calculator.preferred_amount, min_days: nil, max_days: nil) unless quote.ok?
      end
    end

    def quote
      @quote ||= MelhorEnvio::Quote.for_items(
        from: stock_location,
        to: @zipcode,
        items: MelhorEnvio::Quote.line_item_items(@line_items)
      )
    end

    # Where the held items are: the stock location their purchases shipped
    # from (one warehouse today).
    def stock_location
      Spree::Shipment.joins(:inventory_units)
        .find_by(spree_inventory_units: { line_item_id: @line_items.map(&:id) })&.stock_location
    end

    def shipping_methods
      brazil = Spree::Country.find_by(iso: "BR")
      Spree::ShippingMethod.where(available_to_users: true)
        .available_for_address(Spree::Address.new(country: brazil, zipcode: @zipcode))
        .distinct
        .includes(:calculator)
        .select { |method| method.calculator.is_a?(MelhorEnvio::ShippingCalculator) || method.calculator.is_a?(MelhorEnvio::FallbackCalculator) }
    end
  end
end
