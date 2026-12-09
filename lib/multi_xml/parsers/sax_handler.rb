module MultiXML
  module Parsers
    # Shared SAX handler logic for building hash trees from XML events.
    #
    # Provides a stack machine used by both NokogiriSax and LibxmlSax
    # handlers. Parser-specific handlers name elements and attributes
    # themselves and translate their native callbacks into calls on
    # handle_start_element, handle_end_element and append_text.
    #
    # @api private
    module SaxHandler
      # Create a handler with empty state
      #
      # @api private
      # @return [void]
      def initialize
        @result = {}
        @stack = [@result]
        @pending = []
      end

      # Get the parsed result
      #
      # @api private
      # @return [Hash] the parsed hash
      attr_reader :result

      private

      # Get the current element hash on top of the stack
      #
      # @api private
      # @return [Hash] current hash being built
      def current = @stack.last

      # Push a new element and hold its attributes until it ends
      #
      # @api private
      # @param name [String] Element name, already formatted
      # @param attrs [Array<Array>] Attributes as [key, value] pairs
      # @return [void]
      def handle_start_element(name, attrs)
        child = {TEXT_CONTENT_KEY => +""}
        add_child_to_current(name, child)
        @stack << child
        @pending << attrs
      end

      # Apply attributes and pop the current element from the stack
      #
      # @api private
      # @return [void]
      def handle_end_element
        @pending.pop.each { |key, value| add_attr_to_current(key, value) }
        strip_whitespace_content
        @stack.pop
      end

      # Append text to the current element's content
      #
      # @api private
      # @param text [String] Text to append
      # @return [void]
      def append_text(text)
        @stack.last.fetch(TEXT_CONTENT_KEY) << text
      end

      # Add a child element to the current hash, folding on collision
      #
      # @api private
      # @param name [String] Child element name
      # @param child [Hash] Child hash to add
      # @return [void]
      def add_child_to_current(name, child)
        existing = current[name]
        current[name] = case existing
        when Array then existing << child
        when Hash then [existing, child]
        else child
        end
      end

      # Add an attribute value to the current hash (attr wins on collision)
      #
      # Attributes are applied at end_element, after children have already
      # populated the hash. When an attribute collides with a child of the
      # same local name, the attribute is placed first in the resulting
      # array (matching DomParser / REXML behavior and existing tests).
      #
      # @api private
      # @param key [String] Attribute key
      # @param value [String] Attribute value
      # @return [void]
      def add_attr_to_current(key, value)
        existing = current[key]
        current[key] = case existing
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
      # @return [void]
      def strip_whitespace_content
        node = @stack.last
        content = node.fetch(TEXT_CONTENT_KEY)
        should_remove = content.empty? || (node.size > 1 && content.lstrip.empty?)
        node.delete(TEXT_CONTENT_KEY) if should_remove
      end
    end
  end
end
