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

  describe 'writing a profile' do
    let(:resource) do
      provider_resource.new(name: 'domain', ensure: :present, provider: :powershell, log_file_name: "C:\\it's\\fw.log",
                            log_max_size_kilobytes: 4096, disabled_interface_aliases: 'eth0,wi-fi 2')
    end
    let(:provider) { resource.provider }

    before { allow(PuppetX::WindowsFirewall::Powershell).to receive(:run) }

    it 'creates with every declared property, quoted, in one call' do
      provider.create
      provider.flush
      expect(PuppetX::WindowsFirewall::Powershell).to have_received(:run).once.with(
        "Set-NetFirewallProfile -Profile 'domain' -Enabled True -LogFileName 'c:\\it''s\\fw.log' " \
        "-LogMaxSizeKilobytes '4096' -DisabledInterfaceAliases 'eth0','wi-fi 2'",
      )
    end

    it 'updates only the changed properties' do
      provider.log_allowed = 'True'
      provider.flush
      expect(PuppetX::WindowsFirewall::Powershell).to have_received(:run).once.with("Set-NetFirewallProfile -Profile 'domain' -Enabled True -LogAllowed 'True'")
    end

    it 'disables the profile when absent' do
      provider.destroy
      provider.flush
      expect(PuppetX::WindowsFirewall::Powershell).to have_received(:run).once.with("Set-NetFirewallProfile -Profile 'domain' -Enabled False")
    end
  end
end
