require "test_helper"
require "multi_xml/parsers/rexml"

# Tests REXML parser behavior the shared parser tests don't pin down
class RexmlParserTest < Minitest::Test
  cover "MultiXML*"

  def test_parse_strips_namespaces_by_default
    modes = []
    record = lambda do |hash, element, mode|
      modes << mode
      {element.name => hash}
    end

    MultiXML::Parsers::Rexml.stub(:element_to_hash, record) { parse("<a/>") }

    assert_equal [:strip], modes
  end

  def test_keeps_a_prefixed_attribute_named_xmlns
    xml = '<r xmlns:f="urn:f" f:xmlns="v"/>'

    assert_equal({"r" => {"xmlns" => "v"}}, parse(xml))
    assert_equal({"r" => {"xmlns:f" => "urn:f", "f:xmlns" => "v"}}, parse(xml, namespaces: :preserve))
  end

  def test_collects_three_colliding_attributes_in_document_order
    xml = '<r xmlns:a="urn:a" xmlns:b="urn:b" id="1" a:id="2" b:id="3"><id>4</id></r>'

    assert_equal({"r" => {"id" => ["1", "2", "3", {"__content__" => "4"}]}}, parse(xml))
  end

  def test_wraps_an_array_value_in_an_array
    hash = MultiXML::Parsers::Rexml.send(:add_to_hash, {}, "key", %w[a b])

    assert_equal({"key" => [%w[a b]]}, hash)
  end

  private

  def parse(xml, **)
    MultiXML::Parsers::Rexml.parse(StringIO.new(xml), **)
  end
end
