# frozen_string_literal: true

require 'puppet_x/windows_firewall/powershell'

Puppet::Type.type(:windowsfirewall).provide(:powershell) do
  confine operatingsystem: :windows
  confine feature: :pwshlib

  desc <<-EOT
    Manages the three Windows Firewall zones ('domain', 'public', and 'private')
    with Powershell. See the following declaration with a sample of some of
    properties managed:

        windowsfirewall { 'domain':
          ensure                     => present,
          allow_inbound_rules        => 'True',
          allow_local_firewall_rules => 'True',
          allow_local_ipsec_rules    => 'True',
          default_inbound_action     => 'Block',
          default_outbound_action    => 'Allow',
          log_file_name              => '%SYSTEMROOT%\System32\LogFiles\Firewall\domainfw.log',
          log_max_size_kilobytes     => 16384,
        }

    Do note that this provider allows for `puppet resource windowsfirewall`
    to discover currently-set values on the system.
  EOT

  mk_resource_methods

  def initialize(value = {})
    super
    @property_flush = {}
  end

  def self.method_map
    {
      'ensure' => 'Enabled',
      'default_inbound_action' => 'DefaultInboundAction',
      'default_outbound_action' => 'DefaultOutboundAction',
      'allow_inbound_rules' => 'AllowInboundRules',
      'allow_local_firewall_rules' => 'AllowLocalFirewallRules',
      'allow_local_ipsec_rules' => 'AllowLocalIPsecRules',
      'allow_user_apps' => 'AllowUserApps',
      'allow_user_ports' => 'AllowUserPorts',
      'allow_unicast_response_to_multicast' => 'AllowUnicastResponseToMulticast',
      'notify_on_listen' => 'NotifyOnListen',
      'enable_stealth_mode_for_ipsec' => 'EnableStealthModeForIPsec',
      'log_file_name' => 'LogFileName',
      'log_max_size_kilobytes' => 'LogMaxSizeKilobytes',
      'log_allowed' => 'LogAllowed',
      'log_blocked' => 'LogBlocked',
      'log_ignored' => 'LogIgnored',
      'disabled_interface_aliases' => 'DisabledInterfaceAliases',
    }
  end

  def self.instances
    PuppetX::WindowsFirewall::Powershell.run_json(read_command).map { |profile| new(to_properties(profile)) }
  end

  def self.prefetch(resources)
    instances.each do |prov|
      res = resources[prov.name]
      res.provider = prov if res
    end
  end

  # Reads all profiles in one call. -join turns enums into their names and
  # lists into the comma-separated form the type uses.
  def self.read_command
    columns = ['Name', *method_map.values].map { |name| "@{n='#{name}';e={$_.#{name} -join ','}}" }
    "ConvertTo-Json -Compress @(Get-NetFirewallProfile | Select-Object #{columns.join(', ')})"
  end

  def self.to_properties(profile)
    properties = method_map.to_h { |property, name| [property.to_sym, profile[name]] }
    properties[:name] = profile['Name'].downcase
    properties[:ensure] = (properties[:ensure] == 'True') ? :present : :absent
    Puppet.debug "Windowsfirewall found this hash of properties on the system: #{properties}"
    properties
  end

  def method_map
    self.class.method_map
  end

  # Dynamically create setter methods from the method_map above
  method_map.each_key do |key|
    define_method("#{key}=") do |value|
      @property_flush[key.intern] = value
    end
  end

  def exists?
    @property_hash[:ensure] == :present
  end

  def create
    set_profile('True', resource)
  end

  def destroy
    set_profile('False')
  end

  # create and destroy leave @property_flush empty, so they are not repeated here.
  def flush
    set_profile('True', @property_flush) unless @property_flush.empty?
  end

  def set_profile(enabled, values = {})
    command = "Set-NetFirewallProfile -Profile #{quote(resource[:name])} -Enabled #{enabled}"
    method_map.except('ensure').each do |property, name|
      value = values[property.to_sym]
      next unless value

      # The only list property; PowerShell needs its items quoted separately.
      items = (property == 'disabled_interface_aliases') ? value.split(',') : [value]
      command += " -#{name} #{items.map { |item| quote(item) }.join(',')}"
    end
    PuppetX::WindowsFirewall::Powershell.run(command)
  end

  def quote(value)
    "'#{value.to_s.strip.gsub("'", "''")}'"
  end
end
