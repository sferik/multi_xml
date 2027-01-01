require "ox"

module MultiXML
  module Parsers
    # XML parser using the Ox library (fastest pure-Ruby parser)
    #
    # @api private
    module Ox
      extend MultiXML::Parser

      # Exception class raised on Ox parse failure
      # @api private
      ParseError = ::Ox::ParseError

      # Parse XML from an IO object
      #
      # @api private
      # @param io [IO] IO-like object containing XML
      # @param namespaces [Symbol] Namespace handling mode
      # @return [Hash] Parsed XML as a hash
      def self.parse(io, namespaces: :strip)
        handler = Handler.new(namespaces)
        ::Ox.sax_parse(handler, io, convert_special: true, skip: :skip_return)
        handler.result
      end

      # SAX event handler that builds a hash tree while parsing.
      #
      # Ox's SAX callbacks expose element and attribute names in prefixed
      # form (e.g. "atom:feed"). Under :preserve we keep the source form
      # verbatim; under :strip we drop the prefix and filter xmlns
      # declarations out of the attribute stream.
      #
      # @api private
      class Handler
        # Separator between a namespace prefix and a local name
        #
        # @api private
        PREFIX_SEPARATOR = ":".freeze
        private_constant :PREFIX_SEPARATOR

        # Attribute name of a default namespace declaration
        #
        # @api private
        XMLNS = "xmlns".freeze
        private_constant :XMLNS

        # Start of the attribute name of a prefixed namespace declaration
        #
        # @api private
        XMLNS_PREFIX = "xmlns:".freeze
        private_constant :XMLNS_PREFIX

        # Create a new SAX handler
        #
        # @api private
        # @param mode [Symbol] Namespace handling mode
        # @return [Handler] new handler instance
        def initialize(mode)
          @preserve = mode == :preserve
          @stack = [{}]
        end

        # Get the parsed result
        #
        # @api private
        # @return [Hash] the parsed hash
        def result = @stack.first

        # Handle start of an element
        #
        # @api private
        # @param name [Symbol, String] Element name
        # @return [void]
        def start_element(name)
          child = {}
          add_value(current, format_name(name_string(name)), child)
          @stack << child
        end

        # Handle start of a processing instruction or the XML declaration
        #
        # Ox reports their content through `attr` and `text`, as if it belonged
        # to the current element, so collect it in a hash that is thrown away.
        #
        # @api private
        # @param _target [String] Target of the instruction (unused)
        # @return [void]
        def instruct(_target) = @stack << {}

        # Handle end of a processing instruction or the XML declaration
        #
        # @api private
        # @param _target [String] Target of the instruction (unused)
        # @return [void]
        def end_instruct(_target) = @stack.pop

        # Handle an attribute
        #
        # @api private
        # @param name [Symbol, String] Attribute name
        # @param value [String] Attribute value
        # @return [void]
        def attr(name, value)
          name = name_string(name)
          return if xmlns_decl?(name) && !@preserve

          add_attribute_value(current, format_name(name), value)
        end

        # Handle text content (also aliased as `cdata`)
        #
        # @api private
        # @param value [String] Text content
        # @return [void]
        def text(value) = append_text(current, value)
        alias_method :cdata, :text

        # Handle end of an element
        #
        # @api private
        # @param _name [Symbol, String] Element name (unused)
        # @return [void]
        def end_element(_name)
          content = current[TEXT_CONTENT_KEY]
          strip_whitespace_content(content) if content
          @stack.pop
        end

        # Handle parse errors
        #
        # @api private
        # @param message [String] Error message
        # @param line [Integer] Line number
        # @param column [Integer] Column number
        # @return [void]
        # @raise [Ox::ParseError] always
        def error(message, line, column)
          raise ParseError, "#{message} at #{line}:#{column}"
        end

        private

        # Current element hash on top of the stack
        #
        # @api private
        # @return [Hash] current hash being built
        def current = @stack.last

        # Convert an element or attribute name to a String
        #
        # Ox passes names as Symbols, or as Strings when Ox's symbolize
        # option is off. Symbol#name returns the frozen name without the
        # new String that Symbol#to_s allocates.
        #
        # @api private
        # @param name [Symbol, String] Element or attribute name
        # @return [String] the name as a String
        def name_string(name)
          name.instance_of?(Symbol) ? name.name : name
        end

        # Format a prefixed-or-local name according to the namespace mode
        #
        # @api private
        # @param name [String] Prefixed or local name
        # @return [String] formatted name
        def format_name(name)
          return name if @preserve

          name.include?(PREFIX_SEPARATOR) ? name.split(PREFIX_SEPARATOR, 2).last : name
        end

        # Check whether an attribute name is an xmlns declaration
        #
        # @api private
        # @param name [String] Attribute name
        # @return [Boolean] true if xmlns or xmlns:*
        def xmlns_decl?(name)
          name == XMLNS || name.start_with?(XMLNS_PREFIX)
        end

        # Add a value to a hash, folding into an array on collision
        #
        # @api private
        # @param hash [Hash] Target hash
        # @param key [String] Key to add
        # @param value [Object] Value to add
        # @return [void]
        def add_value(hash, key, value)
          existing = hash[key]
          hash[key] = existing ? merge_values(existing, value) : value
        end

        # Append a text fragment to the current node's content
        #
        # SAX parsers may deliver element text in multiple callbacks when
        # inline elements split the text stream. MultiXML represents that
        # as one concatenated ``__content__`` string, not an array.
        #
        # @api private
        # @param hash [Hash] Target hash
        # @param value [String] Text fragment
        # @return [void]
        def append_text(hash, value)
          existing = hash[TEXT_CONTENT_KEY]
          hash[TEXT_CONTENT_KEY] = existing ? "#{existing}#{value}" : value
        end

        # Merge a value with an existing value, creating an array if needed
        #
        # @api private
        # @param existing [Object] Existing value
        # @param value [Object] Value to append
        # @return [Array] array with both values
        def merge_values(existing, value)
          existing.instance_of?(Array) ? existing << value : [existing, value]
        end

        # Add an attribute value while keeping document order on collisions
        #
        # @api private
        # @param hash [Hash] Target hash
        # @param key [String] Attribute key
        # @param value [String] Attribute value
        # @return [void]
        def add_attribute_value(hash, key, value)
          existing = hash[key]
          hash[key] = case existing
          when nil then value
          when Array then insert_attribute_before_children(existing, value)
          when Hash then [value, existing]
          else [existing, value]
          end
        end

        # Insert a later attribute before any child-element entries
        #
        # @api private
        # @param values [Array] Existing colliding values
        # @param value [String] Attribute value to insert
        # @return [Array] Updated value list
        def insert_attribute_before_children(values, value)
          child_index = values.index { |entry| entry.instance_of?(Hash) } || values.length
          values.insert(child_index, value)
        end

        # Remove empty or whitespace-only text content from the current hash
        #
        # @api private
        # @param content [String] Text content of the current hash
        # @return [void]
        def strip_whitespace_content(content)
          should_remove = content.empty? || (current.size > 1 && content.lstrip.empty?)
          current.delete(TEXT_CONTENT_KEY) if should_remove
        end
      end
    end
  end
end
