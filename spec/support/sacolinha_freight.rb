# frozen_string_literal: true

require Rails.root.join("spec/support/melhor_envio_api")

# Melhor Envio's shipping methods for a Brazilian CEP, with the API stubbed
# (spec/support/melhor_envio_api.rb), for the Sacolinha's freight. Include in
# an example group; call #set_up_melhor_envio in a before block.
module SacolinhaFreightSpecHelpers
  def set_up_melhor_envio(stock_location:)
    brazil = Spree::Country.find_by(iso: "BR") || create(:country, iso: "BR", name: "Brasil", states_required: false)
    zone = create(:zone, name: "Brasil", countries: [ brazil ])
    category = Spree::ShippingCategory.first || create(:shipping_category)

    @pac = create(:shipping_method, name: "Correios PAC", zones: [ zone ], shipping_categories: [ category ],
                  calculator: MelhorEnvio::ShippingCalculator.new(preferred_service_id: 1))
    @sedex = create(:shipping_method, name: "Correios SEDEX", zones: [ zone ], shipping_categories: [ category ],
                    calculator: MelhorEnvio::ShippingCalculator.new(preferred_service_id: 2))
    @fallback = create(:shipping_method, name: "Entrega padrão", zones: [ zone ], shipping_categories: [ category ],
                       calculator: MelhorEnvio::FallbackCalculator.new(preferred_amount: 20))

    MelhorEnvio::Quote.cache.clear
    stock_location.update!(zipcode: "01310-100")
    allow(Rails.application.config.x).to receive(:melhor_envio).and_return(MelhorEnvioApi.config)
  end

  def stub_melhor_envio_quote(response = MelhorEnvioApi.quote_response)
    stub_request(:post, MelhorEnvioApi::SANDBOX_URL).to_return(MelhorEnvioApi.json(response))
  end
end
