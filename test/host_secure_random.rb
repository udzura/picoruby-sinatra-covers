# Sinatra requests a session secret while loading, before sessions are disabled.
module SecureRandom
  def self.hex(size)
    File.open("/dev/urandom", "rb") { |io| io.read(size) }.unpack1("H*")
  end
end
