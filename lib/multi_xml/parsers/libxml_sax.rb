require "cgi/escape"
require "libxml-ruby"
require "stringio"
require_relative "sax_handler"
require_relative "libxml"

module MultiXML
  module Parsers
    # SAX-based parser using LibXML (faster for large documents)
    #
    # @api private
    module LibxmlSax
      extend MultiXML::Parser

      # Exception class raised on LibXML parse failure
      # @api private
      ParseError = LibXML::XML::Error

      # Parse XML from a string or IO object
      #
      # @api private
      # @param xml [String, IO] XML content
      # @param namespaces [Symbol] Namespace handling mode
      # @return [Hash] Parsed XML as a hash
      # @raise [LibXML::XML::Error] if XML is malformed
      def self.parse(xml, namespaces: :strip)
        source = xml.respond_to?(:read) ? xml.read : xml
        return {} if source.empty?

        return parse_with_dom(source, namespaces) if dom_fallback?(source, namespaces)

        parse_with_sax(source)
      end

      # Detect whether a start tag has attributes that collide after stripping
      #
      # @api private
      # @param source [String] XML source
      # @return [Boolean] true when stripped attribute locals collide
      def self.stripped_attribute_collision?(source)
        source.scan(%r{<(?![!?/])[^>]+>}).any? do |tag|
          local_names = attribute_names(tag).map { |name| name.split(":").last }
          local_names.uniq.length < local_names.length
        end
      end

      # Extract non-xmlns attribute names from a start tag
      #
      # @api private
      # @param tag [String] Start tag source
      # @return [Array<String>] attribute names
      def self.attribute_names(tag)
        tag.scan(/\s([a-zA-Z_][\w.-]*(?::[a-zA-Z_][\w.-]*)?)\s*=/).flatten.reject do |name|
          name == "xmlns" || name.start_with?("xmlns:")
        end
      end

      # Determine whether libxml_sax must fall back to the DOM parser
      #
      # @api private
      # @param source [String] XML source
      # @param namespaces [Symbol] Namespace handling mode
      # @return [Boolean] true when DOM parsing is required
      def self.dom_fallback?(source, namespaces)
        namespaces == :preserve || stripped_attribute_collision?(source)
      end

      # Parse via the DOM libxml backend
      #
      # @api private
      # @param source [String] XML source
      # @param namespaces [Symbol] Namespace handling mode
      # @return [Hash] Parsed XML as a hash
      def self.parse_with_dom(source, namespaces)
        Libxml.parse(StringIO.new(source), namespaces: namespaces)
      end

      # Parse via libxml-ruby's SAX parser
      #
      # @api private
      # @param source [String] XML source
      # @return [Hash] Parsed XML as a hash
      def self.parse_with_sax(source)
        handler = Handler.new
        parser = LibXML::XML::SaxParser.io(StringIO.new(source))
        parser.callbacks = handler
        parser.parse
        handler.result
      end

      # LibXML SAX handler.
      #
      # It only runs with namespaces stripped (anything else falls back to
      # the DOM parser), so it keeps local names only. libxml-ruby passes
      # element names as qnames and attribute names without their prefix,
      # and it drops xmlns declarations from the attributes.
      #
      # @api private
      class Handler
        include LibXML::XML::SaxParser::Callbacks
        include SaxHandler

        # Handle start of an element
        #
        # @api private
        # @param name [String] Element qname
        # @param attrs [Hash] Attributes as local name => value
        # @return [void]
        def on_start_element(name, attrs)
          handle_start_element(name.split(":", 2).last, attrs.map { |key, value| [key, CGI.unescapeHTML(value)] })
        end

        # Handle end of an element
        #
        # @api private
        # @param _name [String] Element name (unused)
        # @return [void]
        def on_end_element(_name)
          handle_end_element
        end

        # Handle character data (also aliased as `on_cdata_block`)
        #
        # @api private
        # @param text [String] Text content
        # @return [void]
        def on_characters(text) = append_text(text)
        alias_method :on_cdata_block, :on_characters
      end
    end
  end
end
