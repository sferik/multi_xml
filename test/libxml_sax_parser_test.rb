require "test_helper"

begin
  require "multi_xml/parsers/libxml_sax"
rescue LoadError
  # libxml-ruby is not available on every platform; tests that need it skip
end

# Tests LibxmlSax parser behavior the shared parser tests don't pin down
class LibxmlSaxParserTest < Minitest::Test
  cover "MultiXML*"

  def setup
    skip "libxml-ruby not available on this platform" unless MultiXML::Parsers.const_defined?(:LibxmlSax)
  end

  def test_parse_strips_namespaces_by_default
    modes = []
    record = lambda do |_source, namespaces|
      modes << namespaces
      false
    end

    sax.stub(:dom_fallback?, record) { parse("<a/>") }

    assert_equal [:strip], modes
  end

  def test_parse_uses_sax_when_stripping_without_collisions
    dom = ->(*) { flunk "fell back to the DOM parser" }

    result = MultiXML::Parsers::Libxml.stub(:parse, dom) { parse('<r a="1"/>') }

    assert_equal({"r" => {"a" => "1"}}, result)
  end

  def test_parse_strips_only_the_first_prefix_of_an_element
    assert_equal({"y:z" => {}}, parse("<x:y:z/>"))
  end

  def test_attribute_names_reads_short_and_long_prefixed_names_and_spaced_equals
    assert_equal %w[p:b p:key c], sax.attribute_names('<r p:b="1" p:key="2" c = "3">')
  end

  def test_detects_a_collision_in_a_later_tag
    assert sax.stripped_attribute_collision?('<r><c xmlns:a="urn:a" id="1" a:id="2"/></r>')
  end

  def test_names_that_only_end_alike_do_not_collide
    refute sax.stripped_attribute_collision?('<r ad="1" bd="2"/>')
  end

  private

  def sax = MultiXML::Parsers::LibxmlSax

  def parse(xml, **)
    sax.parse(StringIO.new(xml), **)
  end
end
