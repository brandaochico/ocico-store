# frozen_string_literal: true

module SolidusAdmin
  # Banners in solidus_admin (the only admin that has them — the owner works
  # in the new one only): the home page's top banners (Banner). Built on
  # solidus_admin's ResourcesController like its own simple screens; the
  # pages are OcicoAdmin::BannersIndexComponent and BannerFormComponent.
  # Routes are drawn into solidus_admin's engine in config/routes.rb.
  class BannersController < SolidusAdmin::ResourcesController
    # PATCH /admin/banners/positions — the list's "Order" column.
    def positions
      authorize! :update, Banner

      Banner.reposition!(params.fetch(:positions, {}).to_unsafe_h)
      flash[:notice] = t("ocico_admin.banners.order_saved")
      redirect_to solidus_admin.banners_path, status: :see_other
    end

    private

    def resource_class = Banner

    # solidus_admin guesses Spree::<Name> from the controller; ours isn't one.
    def authorization_subject = Banner

    # Every banner on one page: the order is set across all of them.
    def per_page = 100

    def resources_sorting_options
      { position: :asc }
    end

    # An image left unpicked keeps the stored one.
    def permitted_resource_params
      params.require(:banner)
        .permit(:name, :background_color, :active, :desktop_image, :mobile_image)
        .reject { |key, value| key.end_with?("_image") && value.blank? }
    end
  end
end
