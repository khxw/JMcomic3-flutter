use std::net::{IpAddr, SocketAddr, ToSocketAddrs};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use hickory_resolver::config::{NameServerConfig, ResolverConfig};
use hickory_resolver::net::runtime::TokioRuntimeProvider;
use hickory_resolver::TokioResolver;
use reqwest::dns::{Addrs, Name, Resolve, Resolving};
use serde::Serialize;
use serde_json::{json, Value};

use crate::error::{BackendError, BackendResult};

pub const DOH_QUERY_TIMEOUT: Duration = Duration::from_millis(2_500);

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DohMode {
    Off,
    Auto,
    Strict,
}

impl DohMode {
    pub fn parse(value: &str) -> Self {
        match value.trim().to_ascii_lowercase().as_str() {
            "auto" => Self::Auto,
            "strict" | "only" => Self::Strict,
            _ => Self::Off,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Off => "off",
            Self::Auto => "auto",
            Self::Strict => "strict",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DohProvider {
    Alidns,
    Tencent,
    Cloudflare,
    Google,
    Custom,
}

impl DohProvider {
    pub fn parse(value: &str) -> Self {
        match value.trim().to_ascii_lowercase().as_str() {
            "tencent" | "dnspod" | "doh.pub" => Self::Tencent,
            "cloudflare" => Self::Cloudflare,
            "google" => Self::Google,
            "custom" => Self::Custom,
            _ => Self::Alidns,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Alidns => "alidns",
            Self::Tencent => "tencent",
            Self::Cloudflare => "cloudflare",
            Self::Google => "google",
            Self::Custom => "custom",
        }
    }
}

#[derive(Debug, Clone)]
pub struct DohConfig {
    pub mode: DohMode,
    pub provider: DohProvider,
    pub custom_url: String,
    pub bootstrap_ips: Vec<IpAddr>,
}

impl Default for DohConfig {
    fn default() -> Self {
        Self {
            mode: DohMode::Off,
            provider: DohProvider::Alidns,
            custom_url: String::new(),
            bootstrap_ips: Vec::new(),
        }
    }
}

impl DohConfig {
    pub fn from_values(
        mode: &str,
        provider: &str,
        custom_url: &str,
        bootstrap_ips: &str,
    ) -> BackendResult<Self> {
        let mut config = Self {
            mode: DohMode::parse(mode),
            provider: DohProvider::parse(provider),
            custom_url: custom_url.trim().to_string(),
            bootstrap_ips: parse_bootstrap_ips(bootstrap_ips)?,
        }
        .validated()?;
        if config.mode == DohMode::Off {
            config.bootstrap_ips.clear();
        }
        Ok(config)
    }

    pub fn validated(mut self) -> BackendResult<Self> {
        if self.provider == DohProvider::Custom && self.mode != DohMode::Off {
            let url = reqwest::Url::parse(self.custom_url.trim()).map_err(|error| {
                BackendError::Config(format!("invalid DoH URL `{}`: {error}", self.custom_url))
            })?;
            if url.scheme() != "https" {
                return Err(BackendError::Config("DoH URL must use HTTPS".into()));
            }
            if url.host_str().is_none() {
                return Err(BackendError::Config("DoH URL has no host".into()));
            }
            if url.query().is_some() || url.fragment().is_some() {
                return Err(BackendError::Config(
                    "DoH URL must not include a query or fragment".into(),
                ));
            }
            self.custom_url = url.to_string();
        }
        self.bootstrap_ips.sort();
        self.bootstrap_ips.dedup();
        Ok(self)
    }

    pub fn endpoint(&self) -> String {
        match self.provider {
            DohProvider::Alidns => "https://dns.alidns.com/dns-query".into(),
            DohProvider::Tencent => "https://doh.pub/dns-query".into(),
            DohProvider::Cloudflare => "https://cloudflare-dns.com/dns-query".into(),
            DohProvider::Google => "https://dns.google/dns-query".into(),
            DohProvider::Custom => self.custom_url.clone(),
        }
    }

    pub fn bootstrap_ip_strings(&self) -> Vec<String> {
        self.bootstrap_ips.iter().map(ToString::to_string).collect()
    }

    pub fn as_json(&self) -> Value {
        json!({
            "mode": self.mode.as_str(),
            "provider": self.provider.as_str(),
            "url": self.custom_url,
            "bootstrap_ips": self.bootstrap_ip_strings(),
            "endpoint": self.endpoint(),
        })
    }

    fn name_servers(&self) -> BackendResult<Vec<NameServerConfig>> {
        if self.provider != DohProvider::Custom {
            let (ips, server_name): (&[IpAddr], &str) = match self.provider {
                DohProvider::Alidns => (
                    &[
                        IpAddr::V4(std::net::Ipv4Addr::new(223, 5, 5, 5)),
                        IpAddr::V4(std::net::Ipv4Addr::new(223, 6, 6, 6)),
                    ],
                    "dns.alidns.com",
                ),
                DohProvider::Tencent => (
                    &[
                        IpAddr::V4(std::net::Ipv4Addr::new(1, 12, 12, 12)),
                        IpAddr::V4(std::net::Ipv4Addr::new(120, 53, 53, 53)),
                    ],
                    "doh.pub",
                ),
                DohProvider::Cloudflare => (
                    &[
                        IpAddr::V4(std::net::Ipv4Addr::new(1, 1, 1, 1)),
                        IpAddr::V4(std::net::Ipv4Addr::new(1, 0, 0, 1)),
                    ],
                    "cloudflare-dns.com",
                ),
                DohProvider::Google => (
                    &[
                        IpAddr::V4(std::net::Ipv4Addr::new(8, 8, 8, 8)),
                        IpAddr::V4(std::net::Ipv4Addr::new(8, 8, 4, 4)),
                    ],
                    "dns.google",
                ),
                DohProvider::Custom => unreachable!(),
            };
            return Ok(ips
                .iter()
                .map(|ip| {
                    NameServerConfig::https(
                        *ip,
                        Arc::<str>::from(server_name),
                        Some(Arc::<str>::from("/dns-query")),
                    )
                })
                .collect());
        }

        let url = reqwest::Url::parse(&self.custom_url)
            .map_err(|error| BackendError::Config(error.to_string()))?;
        let host = url
            .host_str()
            .ok_or_else(|| BackendError::Config("DoH URL has no host".into()))?;
        let port = url.port_or_known_default().unwrap_or(443);
        let path = if url.path().is_empty() {
            "/dns-query"
        } else {
            url.path()
        };
        let ips = if self.bootstrap_ips.is_empty() {
            (host, port)
                .to_socket_addrs()
                .map_err(|error| {
                    BackendError::Config(format!(
                        "could not bootstrap custom DoH endpoint `{host}`: {error}"
                    ))
                })?
                .map(|address| address.ip())
                .collect::<Vec<_>>()
        } else {
            self.bootstrap_ips.clone()
        };
        let mut servers = Vec::with_capacity(ips.len());
        for ip in ips {
            let mut server =
                NameServerConfig::https(ip, Arc::<str>::from(host), Some(Arc::<str>::from(path)));
            if let Some(connection) = server.connections.first_mut() {
                connection.port = port;
            }
            servers.push(server);
        }
        Ok(servers)
    }
}

fn parse_bootstrap_ips(raw: &str) -> BackendResult<Vec<IpAddr>> {
    raw.split(|character: char| character.is_ascii_whitespace() || matches!(character, ',' | ';'))
        .filter(|value| !value.trim().is_empty())
        .map(|value| {
            value.trim().parse::<IpAddr>().map_err(|_| {
                BackendError::Config(format!("invalid DoH bootstrap IP `{}`", value.trim()))
            })
        })
        .collect()
}

#[derive(Debug, Clone, Serialize)]
pub struct DohStatus {
    pub mode: &'static str,
    pub provider: &'static str,
    pub endpoint: String,
    pub bootstrap_ips: Vec<String>,
    pub last_success_ms: Option<u64>,
    pub last_latency_ms: Option<u64>,
    pub last_error: Option<String>,
    pub fallback_used: bool,
}

#[derive(Debug)]
struct DohRuntimeState {
    last_success_ms: Option<u64>,
    last_latency_ms: Option<u64>,
    last_error: Option<String>,
    fallback_used: bool,
}

struct DohResolverInner {
    config: DohConfig,
    resolver: TokioResolver,
    state: Mutex<DohRuntimeState>,
}

#[derive(Clone)]
pub struct DohResolver {
    inner: Arc<DohResolverInner>,
}

impl DohResolver {
    pub fn new(config: DohConfig) -> BackendResult<Option<Self>> {
        if config.mode == DohMode::Off {
            return Ok(None);
        }
        let name_servers = config.name_servers()?;
        let resolver_config = ResolverConfig::from_name_servers(name_servers);
        let mut builder =
            TokioResolver::builder_with_config(resolver_config, TokioRuntimeProvider::default());
        let options = builder.options_mut();
        options.timeout = DOH_QUERY_TIMEOUT;
        options.attempts = 1;
        options.cache_size = 4_096;
        options.positive_min_ttl = Some(Duration::from_secs(60));
        options.positive_max_ttl = Some(Duration::from_secs(3_600));
        options.negative_min_ttl = Some(Duration::from_secs(15));
        options.negative_max_ttl = Some(Duration::from_secs(300));
        let resolver = builder.build().map_err(|error| {
            BackendError::Config(format!("could not initialize DoH resolver: {error}"))
        })?;
        Ok(Some(Self {
            inner: Arc::new(DohResolverInner {
                config,
                resolver,
                state: Mutex::new(DohRuntimeState {
                    last_success_ms: None,
                    last_latency_ms: None,
                    last_error: None,
                    fallback_used: false,
                }),
            }),
        }))
    }

    pub fn status(&self) -> DohStatus {
        let state = self
            .inner
            .state
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        DohStatus {
            mode: self.inner.config.mode.as_str(),
            provider: self.inner.config.provider.as_str(),
            endpoint: self.inner.config.endpoint(),
            bootstrap_ips: self.inner.config.bootstrap_ip_strings(),
            last_success_ms: state.last_success_ms,
            last_latency_ms: state.last_latency_ms,
            last_error: state.last_error.clone(),
            fallback_used: state.fallback_used,
        }
    }

    pub async fn test_lookup(&self, host: &str) -> Value {
        let host = host.trim();
        if host.is_empty() {
            return json!({
                "ok": false,
                "stage": "invalid_host",
                "message": "test host is empty",
                "status": self.status(),
            });
        }
        let started = Instant::now();
        match self.lookup_ips(host).await {
            Ok(addresses) => json!({
                "ok": true,
                "stage": if self.status().fallback_used { "system_fallback" } else { "doh" },
                "latency_ms": elapsed_ms(started),
                "addresses": addresses.iter().map(ToString::to_string).collect::<Vec<_>>(),
                "status": self.status(),
            }),
            Err(message) => json!({
                "ok": false,
                "stage": classify_doh_error(&message),
                "latency_ms": elapsed_ms(started),
                "message": message,
                "status": self.status(),
            }),
        }
    }

    async fn lookup_ips(&self, host: &str) -> Result<Vec<IpAddr>, String> {
        if should_bypass_doh(host) {
            return system_lookup(host).await;
        }
        let started = Instant::now();
        let fqdn = if host.ends_with('.') {
            host.to_string()
        } else {
            format!("{host}.")
        };
        let lookup =
            tokio::time::timeout(DOH_QUERY_TIMEOUT, self.inner.resolver.lookup_ip(fqdn)).await;
        let addresses = match lookup {
            Err(_) => Err("DoH query timed out".to_string()),
            Ok(Err(error)) => Err(error.to_string()),
            Ok(Ok(lookup)) => {
                let addresses = lookup.iter().collect::<Vec<_>>();
                if addresses.is_empty() {
                    Err("DoH returned no addresses".to_string())
                } else {
                    Ok(addresses)
                }
            }
        };
        match addresses {
            Ok(addresses) => {
                self.record_success(elapsed_ms(started), false, None);
                Ok(addresses)
            }
            Err(error) if self.inner.config.mode == DohMode::Auto => {
                let fallback_started = Instant::now();
                match system_lookup(host).await {
                    Ok(addresses) => {
                        self.record_success(elapsed_ms(fallback_started), true, Some(error));
                        Ok(addresses)
                    }
                    Err(fallback_error) => {
                        let message = format!(
                            "DoH failed: {error}; system DNS fallback failed: {fallback_error}"
                        );
                        self.record_error(message.clone());
                        Err(message)
                    }
                }
            }
            Err(error) => {
                self.record_error(error.clone());
                Err(error)
            }
        }
    }

    fn record_success(&self, latency_ms: u64, fallback_used: bool, error: Option<String>) {
        let mut state = self
            .inner
            .state
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        state.last_success_ms = Some(unix_timestamp_ms());
        state.last_latency_ms = Some(latency_ms);
        state.last_error = error;
        state.fallback_used = fallback_used;
    }

    fn record_error(&self, error: String) {
        let mut state = self
            .inner
            .state
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        state.last_error = Some(error);
        state.fallback_used = false;
    }
}

impl Resolve for DohResolver {
    fn resolve(&self, name: Name) -> Resolving {
        let resolver = self.clone();
        let host = name.as_str().to_string();
        Box::pin(async move {
            let addresses = resolver.lookup_ips(&host).await.map_err(|message| {
                Box::new(std::io::Error::other(message)) as Box<dyn std::error::Error + Send + Sync>
            })?;
            if addresses.is_empty() {
                return Err(Box::new(std::io::Error::other("DoH returned no addresses"))
                    as Box<dyn std::error::Error + Send + Sync>);
            }
            let addrs = addresses
                .into_iter()
                .map(|ip| SocketAddr::new(ip, 0))
                .collect::<Vec<_>>();
            Ok(Box::new(addrs.into_iter()) as Addrs)
        })
    }
}

async fn system_lookup(host: &str) -> Result<Vec<IpAddr>, String> {
    let addresses = tokio::net::lookup_host((host, 0))
        .await
        .map_err(|error| error.to_string())?
        .map(|address| address.ip())
        .collect::<Vec<_>>();
    if addresses.is_empty() {
        Err("system DNS returned no addresses".into())
    } else {
        Ok(addresses)
    }
}

fn should_bypass_doh(host: &str) -> bool {
    let lower = host.trim_end_matches('.').to_ascii_lowercase();
    lower.eq_ignore_ascii_case("localhost")
        || lower.parse::<IpAddr>().is_ok()
        || !lower.contains('.')
        || lower.ends_with(".local")
        || lower.ends_with(".localhost")
}

fn classify_doh_error(message: &str) -> &'static str {
    let lower = message.to_ascii_lowercase();
    if lower.contains("timed out") || lower.contains("timeout") {
        "timeout"
    } else if lower.contains("certificate") || lower.contains("tls") || lower.contains("handshake")
    {
        "tls"
    } else if lower.contains("http") || lower.contains("status") {
        "http"
    } else if lower.contains("no addresses") {
        "no_records"
    } else {
        "query"
    }
}

fn elapsed_ms(started: Instant) -> u64 {
    started.elapsed().as_millis().max(1) as u64
}

fn unix_timestamp_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_millis() as u64)
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builtin_provider_configs_use_https_name_servers() {
        for provider in [
            DohProvider::Alidns,
            DohProvider::Tencent,
            DohProvider::Cloudflare,
            DohProvider::Google,
        ] {
            let config = DohConfig {
                mode: DohMode::Strict,
                provider,
                ..DohConfig::default()
            };
            let servers = config.name_servers().unwrap();
            assert_eq!(servers.len(), 2);
            assert!(servers
                .iter()
                .all(|server| server.connections[0].port == 443));
        }
    }

    #[test]
    fn custom_doh_requires_https_and_parses_bootstrap_ips() {
        let config = DohConfig::from_values(
            "strict",
            "custom",
            "https://dns.example.com/dns-query",
            "1.1.1.1, 8.8.8.8",
        )
        .unwrap();
        assert_eq!(config.bootstrap_ips.len(), 2);
        assert!(DohConfig::from_values(
            "strict",
            "custom",
            "http://dns.example.com/dns-query",
            "1.1.1.1",
        )
        .is_err());
    }

    #[test]
    fn local_names_bypass_doh() {
        assert!(should_bypass_doh("localhost"));
        assert!(should_bypass_doh("192.168.1.10"));
        assert!(should_bypass_doh("router"));
        assert!(should_bypass_doh("printer.local"));
        assert!(!should_bypass_doh("www.example.com"));
    }

    #[tokio::test]
    #[ignore = "requires external DoH network access"]
    async fn live_alidns_lookup_works() {
        let resolver = DohResolver::new(DohConfig {
            mode: DohMode::Strict,
            provider: DohProvider::Alidns,
            ..DohConfig::default()
        })
        .unwrap()
        .unwrap();
        let result = resolver.test_lookup("www.example.com").await;
        assert_eq!(result["ok"], true, "{result}");
        assert_eq!(result["stage"], "doh", "{result}");
    }
}
