require "test_helper"

begin
  require "multi_xml/parsers/nokogiri"
rescue LoadError
  # nokogiri is not available on every platform; tests that need it skip
end

# Tests Nokogiri parser behavior the shared parser tests don't pin down
class NokogiriParserTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "nokogiri not available on this platform" unless MultiXML::Parsers.const_defined?(:Nokogiri)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    record = lambda do |_node, mode:|
      modes << mode
      {}
    end

    MultiXML::Parsers::Nokogiri.stub(:node_to_hash, record) do
      MultiXML::Parsers::Nokogiri.parse(StringIO.new("<a/>"))
    end

    assert_equal [:strip], modes
  end
end
