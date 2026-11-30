# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "trello_cli/cli"

RSpec.describe "attach get" do
  let(:auth) { { key: "test_key", token: "test_token" } }

  around do |example|
    saved = ENV.to_h.slice("TRELLO_API_KEY", "TRELLO_TOKEN", "TRELLO_DEFAULT_BOARD_ID")
    ENV["TRELLO_API_KEY"] = "test_key"
    ENV["TRELLO_TOKEN"] = "test_token"
    ENV["TRELLO_DEFAULT_BOARD_ID"] = "test_board"
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  ensure
    %w[TRELLO_API_KEY TRELLO_TOKEN TRELLO_DEFAULT_BOARD_ID].each { |k| ENV.delete(k) }
    saved.each { |k, v| ENV[k] = v }
  end

  before do
    stub_request(:get, "https://api.trello.com/1/boards/test_board/cards/42")
      .with(query: auth)
      .to_return(status: 200, body: { "id" => "card123" }.to_json,
                 headers: { "Content-Type" => "application/json" })
  end

  def stub_attachments(payload)
    stub_request(:get, "https://api.trello.com/1/cards/card123/attachments")
      .with(query: auth)
      .to_return(status: 200, body: payload.to_json,
                 headers: { "Content-Type" => "application/json" })
  end

  def stub_download(attachment_id, file_name, body)
    stub_request(:get, "https://api.trello.com/1/cards/card123/attachments/#{attachment_id}/download/#{file_name}")
      .to_return(status: 200, body: body)
  end

  # Runs the CLI the way a caller does, capturing output and exit status.
  def get(ref, identifier)
    out = StringIO.new
    original = $stdout
    $stdout = out
    begin
      TrelloCli::Cli.start(["attach", "get", ref, identifier, "-o", File.join(@dir, "out")])
      status = 0
    rescue SystemExit => e
      status = e.status
    end
    [out.string, status]
  ensure
    $stdout = original
  end

  def saved_file
    File.read(File.join(@dir, "out"))
  end

  it "downloads the attachment matching the given file name" do
    stub_attachments([{ "id" => "att1", "name" => "design.md", "fileName" => "design.md" }])
    stub_download("att1", "design.md", "# Design")

    _output, status = get("#42", "design.md")

    expect(status).to eq(0)
    expect(saved_file).to eq("# Design")
  end

  it "downloads by the attachment id that attach list prints" do
    stub_attachments([{ "id" => "6b07379ccb7f0cc7dd9cae13", "name" => "design.md", "fileName" => "design.md" }])
    stub_download("6b07379ccb7f0cc7dd9cae13", "design.md", "# Design")

    _output, status = get("#42", "6b07379ccb7f0cc7dd9cae13")

    expect(status).to eq(0)
    expect(saved_file).to eq("# Design")
  end

  it "refuses to guess when the name matches more than one attachment" do
    stub_attachments([
                       { "id" => "att1", "name" => "notes.md", "fileName" => "notes.md",
                         "date" => "2026-09-01T10:00:00.000Z" },
                       { "id" => "att2", "name" => "notes.md", "fileName" => "notes.md",
                         "date" => "2026-09-14T11:30:00.000Z" }
                     ])

    output, status = get("#42", "notes.md")

    expect(output).to include("Re-run with the attachment ID instead of the name.")
    expect(status).to eq(1)
    expect(a_request(:get, %r{/download/})).not_to have_been_made
  end

  it "reports an error when no attachment matches" do
    stub_attachments([{ "id" => "att1", "name" => "design.md", "fileName" => "design.md" }])

    output, status = get("#42", "ghost.md")

    expect(output).to eq("Error: Attachment not found: ghost.md\n")
    expect(status).to eq(1)
  end
end
