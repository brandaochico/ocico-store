# frozen_string_literal: true

# The Sacolinha — see app/models/sacolinha.rb and "Sacolinha" in
# docs/ARCHITECTURE.md.

# Never pre-select the free "Guardar na Sacolinha" rate.
Spree::Config.shipping_rate_selector_class = "Sacolinha::ShippingRateSelector"

# Starts the hold once paid, captures held card payments at once.
Spree::Config.environment.subscribers << "SacolinhaSubscriber"
