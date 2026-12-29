# Force Spanish (:es) as default locale for ActionMailer and Devise mailers
Rails.application.config.i18n.default_locale = :es
I18n.default_locale = :es

Rails.application.config.to_prepare do
  begin
    require_dependency Rails.root.join('app/controllers/concerns/instagram_concern.rb').to_s
  rescue StandardError => e
    Rails.logger.error("Error loading InstagramConcern: #{e.message}")
  end

  if defined?(InstagramConcern)
    InstagramConcern.module_eval do
      def make_api_request(endpoint, params, error_prefix)
        response = HTTParty.post(
          endpoint,
          body: params,
          headers: {
            'Accept' => 'application/json',
            'Content-Type' => 'application/x-www-form-urlencoded'
          }
        )

        if !response.success? && response.body.to_s.include?('method type: post')
          response = HTTParty.get(
            endpoint,
            query: params,
            headers: { 'Accept' => 'application/json' }
          )
        end

        if !response.success? && params[:client_id].present?
          alt_response = HTTParty.post(
            endpoint,
            body: params.reject { |k, _| k.to_s == 'client_id' },
            headers: {
              'Accept' => 'application/json',
              'Content-Type' => 'application/x-www-form-urlencoded'
            }
          )
          response = alt_response if alt_response.success?
        end

        unless response.success?
          Rails.logger.error "#{error_prefix}. Status: #{response.code}, Body: #{response.body}"
          raise "#{error_prefix}: #{response.body}"
        end

        begin
          JSON.parse(response.body)
        rescue JSON::ParserError => e
          ChatwootExceptionTracker.new(e).capture_exception
          Rails.logger.error "Invalid JSON response: #{response.body}"
          raise e
        end
      end
    end
  end
end

# La marca en lo que arma el servidor: correos, chat de la página web («Desarrollado por…»), encuestas y centro de ayuda. Chatwoot saca ese
# nombre y ese enlace de la configuración guardada en la base; aquí solo se cambian al leerlos, así que la base queda igual. Si alguien pone
# otro nombre en el administrador, manda ese.
module SinHuellasMarca
  CAMBIOS = {
    'INSTALLATION_NAME' => ['Chatwoot', 'Chat Sin Huellas'],
    'BRAND_NAME' => ['Chatwoot', 'Chat Sin Huellas'],
    'BRAND_URL' => ['https://www.chatwoot.com', 'https://www.sinhuellas.co'],
    'WIDGET_BRAND_URL' => ['https://www.chatwoot.com', 'https://www.sinhuellas.co']
  }.freeze

  private

  def load_from_cache(config_key)
    valor = super
    de_fabrica, nuestro = CAMBIOS[config_key.to_s]
    de_fabrica && valor == de_fabrica ? nuestro : valor
  end
end

Rails.application.config.to_prepare do
  begin
    GlobalConfig.singleton_class.prepend(SinHuellasMarca)
  rescue StandardError => e
    Rails.logger.error("Marca de Sin Huellas: #{e.message}")
  end
end
