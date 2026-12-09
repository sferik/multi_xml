require "test_helper"

begin
  require "multi_xml/parsers/nokogiri_sax"
rescue LoadError
  # nokogiri is not available on every platform; tests that need it skip
end

# Tests NokogiriSax parser behavior the shared parser tests don't pin down
class NokogiriSaxParserTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "nokogiri not available on this platform" unless MultiXML::Parsers.const_defined?(:NokogiriSax)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    build = MultiXML::Parsers::NokogiriSax::Handler.method(:new)
    record = lambda do |mode|
      modes << mode
      build.call(mode)
    end

    MultiXML::Parsers::NokogiriSax::Handler.stub(:new, record) { parse("<a/>") }

    assert_equal [:strip], modes
  end

  def test_error_raises_a_syntax_error_with_the_message
    error = assert_raises(Nokogiri::XML::SyntaxError) do
      MultiXML::Parsers::NokogiriSax::Handler.new(:strip).error("boom")
    end

    assert_equal "boom", error.message
  end

  def test_collects_three_colliding_attributes_in_document_order
    xml = '<r xmlns:a="urn:a" xmlns:b="urn:b" id="1" a:id="2" b:id="3"/>'

    assert_equal({"r" => {"id" => %w[1 2 3]}}, parse(xml))
  end

  private

  def parse(xml, **)
    MultiXML::Parsers::NokogiriSax.parse(StringIO.new(xml), **)
  end
end
