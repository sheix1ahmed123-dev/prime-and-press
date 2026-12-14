import { protectIdentifier } from "./tokens.js";

interface RedisEvaluator {
  eval(
    script: string,
    numberOfKeys: number,
    ...args: string[]
  ): Promise<unknown>;
}

const script = `
local allowed = 1

for i = 1, #KEYS do
  local count = tonumber(
    redis.call('GET', KEYS[i]) or '0'
  )

  if count >= tonumber(ARGV[i]) then
    allowed = 0
  end
end

if allowed == 0 then
  return 0
end

for i = 1, #KEYS do
  local count = redis.call('INCR', KEYS[i])

  if count == 1 then
    redis.call('EXPIRE', KEYS[i], 900)
  end
end

return 1
`;

export class LoginRateLimiter {
  constructor(
    private readonly redis: RedisEvaluator,
    private readonly identifierKey: Uint8Array
  ) {}

  async allow(
    email: string,
    trustedIp: string
  ): Promise<boolean> {
    if (
      email.length > 254 ||
      !trustedIp ||
      trustedIp.length > 128
    ) {
      return false;
    }

    const account = protectIdentifier(
      `account:${email.trim().toLowerCase()}`,
      this.identifierKey
    ).toString("hex");

    const ip = protectIdentifier(
      `ip:${trustedIp}`,
      this.identifierKey
    ).toString("hex");

    try {
      const result = await this.redis.eval(
        script,
        2,
        `prime-and-press:auth:account:${account}`,
        `prime-and-press:auth:ip:${ip}`,
        "5",
        "30"
      );

      return result === 1;
    } catch {
      // Redis unavailable: do not bypass throttling.
      return false;
    }
  }
}
