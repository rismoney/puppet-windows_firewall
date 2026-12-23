# frozen_string_literal: true

require 'json'

module PuppetX
  module WindowsFirewall
    # Runs PowerShell through one persistent pwshlib session shared by every
    # windows_firewall provider, so a run pays the process start-up cost once.
    module Powershell
      def self.manager
        require 'ruby-pwsh'
        Pwsh::Manager.instance(Pwsh::Manager.powershell_path, Pwsh::Manager.powershell_args)
      end

      # Runs the code and returns its stdout. Any PowerShell error raises.
      def self.run(code)
        result = manager.execute("$ErrorActionPreference = 'Stop'\n#{code}")
        return result[:stdout].to_s if result[:exitcode] == 0 # rubocop:disable Style/NumericPredicate -- exitcode can be nil

        message = [result[:errormessage], *result[:stderr]].compact.join("\n").strip
        raise Puppet::Error, "PowerShell failed (exit #{result[:exitcode]}): #{message}"
      end

      # Runs code that prints JSON and returns the parsed value.
      def self.run_json(code)
        JSON.parse(run(code))
      end
    end
  end
end
