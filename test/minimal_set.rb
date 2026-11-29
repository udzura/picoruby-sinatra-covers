class ProbeInput
  def read
    ""
  end

  def rewind
    0
  end
end

class ProbeApp < Sinatra::Base
  get "/" do
    raise "boom"
  end
end

env = {
  "REQUEST_METHOD" => "GET",
  "SCRIPT_NAME" => "",
  "PATH_INFO" => "/",
  "QUERY_STRING" => "",
  "SERVER_NAME" => "example.com",
  "SERVER_PORT" => "80",
  "SERVER_PROTOCOL" => "HTTP/1.1",
  "HTTP_HOST" => "example.com",
  "CONTENT_TYPE" => "text/plain",
  "CONTENT_LENGTH" => "0",
  "rack.url_scheme" => "http",
  "rack.input" => ProbeInput.new,
  "rack.errors" => nil,
}

p ProbeApp.call(env)
