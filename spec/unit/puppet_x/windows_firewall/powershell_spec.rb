# frozen_string_literal: true

require 'spec_helper'
require 'puppet_x/windows_firewall/powershell'

describe PuppetX::WindowsFirewall::Powershell do
  before do
    manager = double('Pwsh::Manager', execute: result) # rubocop:disable RSpec/VerifiedDoubles
    allow(described_class).to receive(:manager).and_return(manager)
  end

  context 'when PowerShell succeeds' do
    let(:result) { { exitcode: 0, stdout: "[{\"a\":1}]\r\n", stderr: [], errormessage: nil } }

    it { expect(described_class.run('x')).to eq "[{\"a\":1}]\r\n" }
    it { expect(described_class.run_json('x')).to eq [{ 'a' => 1 }] }
  end

  context 'when the code throws' do
    let(:result) { { exitcode: 1, stdout: nil, stderr: [], errormessage: "boom\r\n" } }

    it { expect { described_class.run('x') }.to raise_error(Puppet::Error, 'PowerShell failed (exit 1): boom') }
  end

  context 'when the session dies' do
    let(:result) { { exitcode: -1, stderr: ['broken pipe'] } }

    it { expect { described_class.run('x') }.to raise_error(Puppet::Error, %r{broken pipe}) }
  end
end
