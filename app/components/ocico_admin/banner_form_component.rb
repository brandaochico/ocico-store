# frozen_string_literal: true

module OcicoAdmin
  # solidus_admin's page for adding or editing a Banner, registered as both
  # "banners/new" and "banners/edit" in config/initializers/solidus_admin.rb.
  # Built from solidus_admin's own page, panel and field components; the
  # images are plain file fields (solidus_admin has no upload component),
  # each with a preview of the current art on the chosen background colour.
  # Wrapped in the :resource_form frame because ResourcesController re-renders
  # a form with errors by replacing that frame.
  class BannerFormComponent < SolidusAdmin::Resources::BaseComponent
    include SolidusAdmin::Layout::PageHelpers

    def form_id
      "banner_form"
    end

    def form_url
      @banner.persisted? ? solidus_admin.banner_path(@banner) : solidus_admin.banners_path
    end

    def title
      @banner.persisted? ? @banner.name_was.presence || @banner.name : t("ocico_admin.banners.new")
    end

    def error_for(attribute)
      @banner.errors.full_messages_for(attribute).to_sentence.presence
    end

    def hint_for(attachment)
      width, height = Banner::IMAGES.fetch(attachment)
      t("ocico_admin.banners.image_hint", width:, height:)
    end

    # The stored art, as the home page shows it. None for a file just picked
    # in a form that failed to save: it isn't stored yet.
    def preview(attachment)
      return unless @banner.persisted? && @banner.send(attachment).attached?
      return if @banner.attachment_changes.key?(attachment.to_s)

      main_app.rails_storage_proxy_path(@banner.display_image(attachment))
    end
  end
end
