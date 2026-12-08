require "test_helper"

begin
  require "multi_xml/parsers/ox"
rescue LoadError
  # ox is not available on Windows / JRuby; tests that need it skip
end

# Tests the Ox SAX handler directly, with the callbacks Ox would send
class OxHandlerTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "ox not available on this platform" unless MultiXML::Parsers.const_defined?(:Ox)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    build = MultiXML::Parsers::Ox::Handler.method(:new)
    record = lambda do |mode|
      modes << mode
      build.call(mode)
    end

    MultiXML::Parsers::Ox::Handler.stub(:new, record) { MultiXML::Parsers::Ox.parse(StringIO.new("<a/>")) }

    assert_equal [:strip], modes
  end

  def test_parse_ignores_ox_default_options
    original = ::Ox.default_options
    ::Ox.default_options = {convert_special: false, symbolize_keys: false}
    xml = StringIO.new('<x:a x:b="&amp;">&lt;</x:a>')

    assert_equal({"a" => {"b" => "&", "__content__" => "<"}}, MultiXML::Parsers::Ox.parse(xml))
  ensure
    ::Ox.default_options = original
  end

  def test_error_raises_the_parser_error_with_the_position
    error = assert_raises(MultiXML::Parsers::Ox::ParseError) { new_handler.error("boom", 3, 7) }

    assert_equal "boom at 3:7", error.message
  end

  def test_uses_the_name_of_a_symbol_without_a_copy
    handler = new_handler
    handler.start_element(:root)

    assert_same :root.name, handler.result.keys.first
  end

  def test_strips_only_the_first_prefix
    handler = new_handler
    handler.start_element(:"a:b:c")
    handler.end_element(:"a:b:c")

    assert_equal({"b:c" => {}}, handler.result)
  end

  def test_keeps_the_first_text_fragment_without_a_copy
    text = +"hello"
    handler = new_handler
    handler.start_element(:root)
    handler.text(text)

    assert_same text, handler.result["root"]["__content__"]
  end

  def test_removes_empty_text
    handler = new_handler
    handler.start_element(:root)
    handler.text("")
    handler.end_element(:root)

    assert_equal({"root" => {}}, handler.result)
  end

  def test_inserts_an_attribute_before_child_hashes_in_an_existing_array
    hash = {"id" => ["111", {"__content__" => "child"}]}

    new_handler.send(:add_attribute_value, hash, "id", "222")

    assert_equal({"id" => ["111", "222", {"__content__" => "child"}]}, hash)
  end

  private

  def new_handler(mode = :strip)
    MultiXML::Parsers::Ox::Handler.new(mode)
  end
end
