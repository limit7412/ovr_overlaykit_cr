require "./spec_helper"

describe OvrOverlaykit::Hit do
  it "左と上の縁は含み、右と下の縁は含まない" do
    hit = OvrOverlaykit::Hit.new(10.0, 20.0, 30.0, 40.0, "a")
    hit.contains?(10.0, 20.0).should be_true
    hit.contains?(39.9, 59.9).should be_true
    hit.contains?(40.0, 30.0).should be_false
    hit.contains?(20.0, 60.0).should be_false
    hit.contains?(9.9, 30.0).should be_false
  end

  it "重なっているときは、先に並べたほうを返す" do
    hits = [OvrOverlaykit::Hit.new(0.0, 0.0, 10.0, 10.0, "first"), OvrOverlaykit::Hit.new(0.0, 0.0, 20.0, 20.0, "second")]
    OvrOverlaykit::Hit.find(hits, 5.0, 5.0).try(&.action).should eq "first"
    OvrOverlaykit::Hit.find(hits, 15.0, 15.0).try(&.action).should eq "second"
    OvrOverlaykit::Hit.find(hits, 25.0, 25.0).should be_nil
  end
end

describe OvrOverlaykit::Action do
  it "項目の名前と向きを綴り、読み戻す" do
    action = OvrOverlaykit::Action.set("power_off.enabled", 1)
    action.should eq "set:power_off.enabled:1"
    OvrOverlaykit::Action.parse_set(action).should eq({"power_off.enabled", 1})
  end

  it "項目の名前に区切りの字が入っていても、向きを末尾から読む" do
    OvrOverlaykit::Action.parse_set("set:rule:3:title:-1").should eq({"rule:3:title", -1})
  end

  it "向きは -1 から 1 に丸める" do
    OvrOverlaykit::Action.parse_set("set:a.number:9").should eq({"a.number", 1})
    OvrOverlaykit::Action.parse_set("set:a.number:-9").should eq({"a.number", -1})
  end

  it "形の合わない綴りは読まない" do
    OvrOverlaykit::Action.parse_set("set:a.number").should be_nil
    OvrOverlaykit::Action.parse_set("set::1").should be_nil
    OvrOverlaykit::Action.parse_set("set:a.number:x").should be_nil
    OvrOverlaykit::Action.parse_set("unknown").should be_nil
    OvrOverlaykit::Action.parse_tab("tab:").should be_nil
    OvrOverlaykit::Action.parse_tab("set:a:1").should be_nil
  end

  it "タブの名前を綴り、読み戻す" do
    OvrOverlaykit::Action.tab("general").should eq "tab:general"
    OvrOverlaykit::Action.parse_tab("tab:general").should eq "general"
  end
end

describe "OvrOverlaykit::Action の、設定のページの綴り" do
  it "キーボードを出す action を綴り、読み戻す" do
    OvrOverlaykit::Action.edit("name").should eq "edit:name"
    OvrOverlaykit::Action.parse_edit("edit:a:b").should eq "a:b"
    OvrOverlaykit::Action.parse_edit("edit:").should be_nil
    OvrOverlaykit::Action.parse_edit("set:a:0").should be_nil
  end

  it "枚を送る action を綴り、読み戻す" do
    OvrOverlaykit::Action.scroll(2).should eq "scroll:2"
    OvrOverlaykit::Action.parse_scroll("scroll:2").should eq 2
    OvrOverlaykit::Action.parse_scroll("scroll:-3").should eq 0
    OvrOverlaykit::Action.parse_scroll("scroll:x").should be_nil
    OvrOverlaykit::Action.parse_scroll("inner:2").should be_nil
  end

  it "欄を送る action を綴り、読み戻す" do
    OvrOverlaykit::Action.inner(7).should eq "inner:7"
    OvrOverlaykit::Action.parse_inner("inner:7").should eq 7
    OvrOverlaykit::Action.parse_inner("inner:-1").should eq 0
    OvrOverlaykit::Action.parse_inner("inner:").should be_nil
  end
end
