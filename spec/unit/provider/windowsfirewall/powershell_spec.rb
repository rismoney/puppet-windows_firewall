# frozen_string_literal: true

require 'spec_helper'
provider_resource = Puppet::Type.type(:windowsfirewall)
provider_class = provider_resource.provider(:powershell)

describe provider_class do
  context 'operating system confine' do
    subject do
      provider_class.confine_collection.summary[:variable][:operatingsystem]
    end

    it { is_expected.to eq ['windows'] }
  end

  describe '.instances' do
    before do
      profiles = [
        { 'Name' => 'Domain', 'Enabled' => 'True', 'LogFileName' => 'C:\logs\fw.log', 'DisabledInterfaceAliases' => 'eth0,eth1' },
        { 'Name' => 'Public', 'Enabled' => 'False' },
      ]
      allow(PuppetX::WindowsFirewall::Powershell).to receive(:run_json).and_return(profiles)
    end

    it 'reads every profile with one PowerShell call' do
      expect(provider_class.instances.map { |i| [i.name, i.ensure] }).to eq [['domain', :present], ['public', :absent]]
      expect(PuppetX::WindowsFirewall::Powershell).to have_received(:run_json).once
    end

    it 'keeps values that contain a colon' do
      expect(provider_class.instances.first.log_file_name).to eq 'C:\logs\fw.log'
    end
  end
end
