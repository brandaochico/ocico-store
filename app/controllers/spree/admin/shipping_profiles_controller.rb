# frozen_string_literal: true

module Spree
  module Admin
    # Settings → Shipping → Shipping Profiles (see ShippingProfile).
    class ShippingProfilesController < ResourceController
      private

      # ResourceController assumes a Spree:: model; this one is the app's own.
      def model_class
        ShippingProfile
      end

      def collection
        super.ordered
      end

      def permitted_resource_params
        params.require(:shipping_profile).permit(:name, *ShippingProfile::DIMENSIONS)
      end
    end
  end
end
