require "cgi/escape"
require "nokogiri"
require "stringio"
require_relative "sax_handler"

module MultiXML
  module Parsers
    # SAX-based parser using Nokogiri (faster for large documents)
    #
    # @api private
    module NokogiriSax
      extend MultiXML::Parser

      # Exception class raised on Nokogiri parse failure
      # @api private
      ParseError = ::Nokogiri::XML::SyntaxError

      # Parse XML from a string or IO object
      #
      # @api private
      # @param xml [String, IO] XML content
      # @param namespaces [Symbol] Namespace handling mode
      # @return [Hash] Parsed XML as a hash
      # @raise [Nokogiri::XML::SyntaxError] if XML is malformed
      def self.parse(xml, namespaces: :strip)
        io = xml.respond_to?(:read) ? xml : StringIO.new(xml)
        return {} if io.eof?

        handler = Handler.new(namespaces)
        ::Nokogiri::XML::SAX::Parser.new(handler).parse(io)
        handler.result
      end

      # Nokogiri SAX handler.
      #
      # Nokogiri always invokes `start_element_namespace` (even for documents
      # without namespaces — prefix/uri come through as nil). We don't define
      # `start_element` because it would never fire.
      #
      # @api private
      class Handler < ::Nokogiri::XML::SAX::Document
        include SaxHandler

        # Create a handler for the given namespace mode
        #
        # @api private
        # @param mode [Symbol] Namespace handling mode
        # @return [Handler] new handler instance
        def initialize(mode)
          super()
          @preserve = mode == :preserve
        end

        # Handle parse errors
        #
        # @api private
        # @param message [String] Error message
        # @return [void]
        # @raise [Nokogiri::XML::SyntaxError] always
        def error(message)
          raise ::Nokogiri::XML::SyntaxError, message
        end

        # Handle start of a namespaced element
        #
        # Signature is fixed by the Nokogiri SAX protocol.
        #
        # @api private
        # @param local [String] Local element name
        # @param attrs [Array<Nokogiri::XML::SAX::Parser::Attribute>] Attributes
        # @param prefix [String, nil] Element namespace prefix
        # @param _uri [String, nil] Element namespace URI (unused)
        # @param ns [Array] Namespace declarations as [prefix, uri] pairs
        # @return [void]
        def start_element_namespace(local, attrs, prefix, _uri, ns) # rubocop:disable Naming/MethodParameterName
          attr_pairs = attrs.map { |attr| [format_name(attr.prefix, attr.localname), CGI.unescapeHTML(attr.value)] }
          handle_start_element(format_name(prefix, local), preserved_ns_decls(ns) + attr_pairs)
        end

        # Handle end of a namespaced element
        #
        # @api private
        # @param _local [String] Local element name (unused)
        # @param _prefix [String, nil] Namespace prefix (unused)
        # @param _uri [String, nil] Namespace URI (unused)
        # @return [void]
        def end_element_namespace(_local, _prefix, _uri)
          handle_end_element
        end

        # Handle character data
        #
        # @api private
        # @param text [String] Text content
        # @return [void]
        def characters(text) = append_text(text)
        alias_method :cdata_block, :characters

        private

        # Turn xmlns declarations into attribute pairs under :preserve
        #
        # @api private
        # @param ns_decls [Array] Declarations as [prefix, uri] pairs
        # @return [Array<Array>] [xmlns key, uri] pairs (empty outside :preserve)
        def preserved_ns_decls(ns_decls)
          return [] unless @preserve

          ns_decls.map { |prefix, uri| [prefix ? "xmlns:#{prefix}" : "xmlns", uri] }
        end

        # Produce a name string for a [prefix, local] pair
        #
        # @api private
        # @param prefix [String, nil] Namespace prefix
        # @param local [String] Local part of the name
        # @return [String] formatted name
        def format_name(prefix, local)
          (@preserve && prefix) ? "#{prefix}:#{local}" : local
        end
      end
    end
  end
end
