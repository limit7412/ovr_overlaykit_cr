require "./spec_helper"
require "yaml"

describe "OvrOverlaykit::VERSION" do
  it "shard.yml の version と同じである" do
    shard = YAML.parse(File.read(File.join(__DIR__, "..", "shard.yml")))
    OvrOverlaykit::VERSION.should eq shard["version"].as_s
  end

  it "X.Y.Z の形である" do
    OvrOverlaykit::VERSION.should match(/\A\d+\.\d+\.\d+\z/)
  end
end
