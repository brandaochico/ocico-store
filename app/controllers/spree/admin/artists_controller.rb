# frozen_string_literal: true

module Spree
  module Admin
    # Products → Artists: the illustrators offered for the "artist" product
    # property and the storefront's artist filter (see Artist).
    class ArtistsController < ResourceController
      private

      # ResourceController assumes a Spree:: model; this one is the app's own.
      def model_class
        Artist
      end

      def collection
        super.alphabetical
      end

      def permitted_resource_params
        params.require(:artist).permit(:name)
      end
    end
  end
end
