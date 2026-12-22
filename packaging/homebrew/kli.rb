# Homebrew formula template for the DRINGOT/tap tap (Formula/kli.rb).
# At release: update `url` to the new tag and `sha256` to the archive digest
#   curl -sL <url> | shasum -a 256
class Kli < Formula
  desc "Kubernetes CLI Interface: fzf TUI that teaches kubectl and guards prod"
  homepage "https://github.com/DRINGOT/kli"
  url "https://github.com/DRINGOT/kli/archive/refs/tags/v1.0.0.tar.gz"
  # Placeholder: the v1.0.0 tag does not exist yet.
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"
  license "GPL-3.0-only"

  depends_on "fzf"
  depends_on "kubernetes-cli"
  depends_on "jq" => :recommended

  def install
    # Same tree as the repository: scripts in libexec/, data in share/.
    # Modules find share/ and VERSION next to their own directory.
    libexec.install "libexec", "share", "completions", "VERSION"
    bin.install_symlink libexec/"libexec/kli"
    bin.install_symlink libexec/"completions/kli-completion"
  end

  def caveats
    <<~EOS
      Shell completion:
        echo 'source #{opt_bin}/kli-completion' >> ~/.zshrc

      Optional tools: openssl (kli certs), gcloud (kli gke), kind + docker (kli lab).
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/kli --version")
    assert_match "health", shell_output("#{bin}/kli --commands")
  end
end
