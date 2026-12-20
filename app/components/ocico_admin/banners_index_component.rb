# frozen_string_literal: true

module OcicoAdmin
  # solidus_admin's Banners list (SolidusAdmin::BannersController), registered
  # as "banners/index" in config/initializers/solidus_admin.rb; the page and
  # table are solidus_admin's own (UI::Pages::Index). Each row's "Order" is a
  # number field: the header's "Save order" button sends them all to
  # #positions, which renumbers the banners (Banner.reposition!). The fields
  # belong to a form outside the table (the `form` attribute), since the
  # table already sits in the batch actions' form and forms can't nest.
  class BannersIndexComponent < SolidusAdmin::UI::Pages::Index::Component
    POSITIONS_FORM_ID = "banner_positions_form"

    def model_class
      Banner
    end

    def title
      t("ocico_admin.banners.title")
    end

    def row_url(banner)
      solidus_admin.edit_banner_path(banner)
    end

    def page_actions
      safe_join [
        form_tag(solidus_admin.positions_banners_path, method: :patch, id: POSITIONS_FORM_ID, class: "hidden") { "" },
        (render component("ui/button").new(scheme: :secondary, type: :submit, form: POSITIONS_FORM_ID, text: t("ocico_admin.banners.save_order")) if rows.any?),
        render(component("ui/button").new(tag: :a, text: t("ocico_admin.banners.add"), href: solidus_admin.new_banner_path, icon: "add-line"))
      ]
    end

    def batch_actions
      [
        {
          label: t("ocico_admin.banners.delete"),
          action: solidus_admin.banners_path,
          method: :delete,
          icon: "delete-bin-7-line",
          require_confirmation: true
        }
      ]
    end

    def columns
      [ preview_column, name_column, color_column, active_column, position_column ]
    end

    private

    # The desktop art on its own background, as on the home page.
    def preview_column
      {
        header: :desktop_image,
        data: ->(banner) do
          tag.div(class: "h-12 w-24 rounded-sm border border-gray-100 overflow-hidden", style: "background-color: #{banner.background_color}") do
            if banner.desktop_image.attached?
              image_tag main_app.rails_storage_proxy_path(banner.display_image(:desktop_image)), alt: "", class: "h-full w-full object-contain"
            end
          end
        end
      }
    end

    def name_column
      {
        header: :name,
        data: ->(banner) { link_to banner.name, row_url(banner), class: "body-link" }
      }
    end

    def color_column
      {
        header: :background_color,
        data: ->(banner) do
          tag.div(class: "flex items-center gap-2") do
            tag.span(class: "inline-block h-5 w-5 rounded-full border border-gray-300", style: "background-color: #{banner.background_color}") +
              tag.code(banner.background_color, class: "text-sm")
          end
        end
      }
    end

    def active_column
      {
        header: :active,
        data: ->(banner) { banner.active? ? component("ui/badge").yes : component("ui/badge").no }
      }
    end

    def position_column
      {
        header: :position,
        data: ->(banner) do
          tag.div(class: "w-20") do
            render component("ui/forms/input").new(
              type: :number,
              size: :s,
              min: 1,
              step: 1,
              name: "positions[#{banner.id}]",
              value: banner.position,
              form: POSITIONS_FORM_ID,
              "aria-label": t("ocico_admin.banners.position_of", name: banner.name)
            )
          end
        end
      }
    end
  end
end
