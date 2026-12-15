# frozen_string_literal: true

module Spree
  module Admin
    # Products → Collections: the "Coleções" taxonomy's sets (see
    # app/overrides/collection_taxon.rb), with the fields the storefront's
    # /colecoes page shows — name, set code, release date, country and sprite.
    #
    # Its own screen rather than Solidus's taxonomy tree because the tree only
    # edits name, permalink and description, and a collection is always a flat
    # child of the taxonomy root. Not a ResourceController: that derives
    # @collection from the controller name, the very ivar it lists into.
    class CollectionsController < BaseController
      helper CollectionCountriesHelper
      helper_method :collection_url

      before_action :load_taxonomy
      before_action :load_collection, only: %i[edit update destroy]

      def index
        @collections = @taxonomy.taxons.collections
          .order(Arel.sql("released_on DESC NULLS LAST"), :name)
          .with_attached_sprite
      end

      def new
        @collection = @taxonomy.taxons.new(parent: @taxonomy.root)
      end

      def create
        @collection = @taxonomy.taxons.new(parent: @taxonomy.root)
        save_collection(:new, :successfully_created)
      end

      def edit
      end

      def update
        save_collection(:edit, :successfully_updated)
      end

      def destroy
        @collection.destroy!
        flash[:success] = flash_message_for(@collection, :successfully_removed)

        respond_to do |format|
          format.html { redirect_to spree.admin_collections_path }
          format.js { render_js_for_destroy }
        end
      end

      private

      # What the shared new/edit buttons' "Cancel" links back to.
      def collection_url
        spree.admin_collections_path
      end

      def model_class
        Spree::Taxon
      end

      # Created on the fly so a database the catalog seed never ran on can
      # still get its first collection from here.
      def load_taxonomy
        @taxonomy = Spree::Taxonomy.find_or_create_by!(name: Collections::TAXONOMY_NAME)
      end

      # By id: a taxon's to_param is its permalink ("colecoes/151"), which
      # every link here overrides with the id.
      def load_collection
        @collection = @taxonomy.taxons.collections.find(params[:id])
      end

      def save_collection(failure_template, success_message)
        sprite = collection_params[:sprite].presence
        @collection.assign_attributes(collection_params.except(:remove_sprite))
        @collection.sprite = nil if collection_params[:remove_sprite] == "1" && sprite.nil?

        if @collection.save
          # Creating a taxon, acts_as_nested_set reloads it inside its own
          # after_save (to place it under its parent), and a reload discards
          # the attachment Active Storage was about to save. So a new
          # collection gets its sprite in a second step; the validation
          # already ran on it above.
          @collection.sprite.attach(sprite) if sprite && !@collection.sprite.attached?

          flash[:success] = flash_message_for(@collection, success_message)
          redirect_to spree.admin_collections_path
        else
          render failure_template, status: :unprocessable_content
        end
      end

      def collection_params
        params.require(:collection).permit(
          :name, :description, :released_on, :country_iso, :sprite, :remove_sprite,
          :sprite_credit_name, :sprite_credit_url
        )
      end
    end
  end
end
