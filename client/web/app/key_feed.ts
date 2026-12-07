// Copyright 2026 The Outline Authors
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

export const KEY_FEED_URL = 'https://aitube.fly.dev/api/outline/keys';

export interface NamedAccessKey {
  name: string;
  key: string;
}

export function parseKeyFeedResponse(data: unknown): NamedAccessKey[] {
  if (!data || typeof data !== 'object' || !('keys' in data)) {
    throw new Error('The key feed response must contain a keys array.');
  }
  const keys = (data as {keys: unknown}).keys;
  if (!Array.isArray(keys)) {
    throw new Error('The key feed response must contain a keys array.');
  }
  if (
    keys.some(
      item =>
        !item ||
        typeof item !== 'object' ||
        !('name' in item) ||
        !('key' in item) ||
        typeof item.name !== 'string' ||
        !item.name.trim() ||
        typeof item.key !== 'string' ||
        (!item.key.trim().startsWith('ss://') &&
          !item.key.trim().startsWith('ssconf://'))
    )
  ) {
    throw new Error('The key feed contains an invalid Outline access key.');
  }
  const uniqueKeys = new Map<string, NamedAccessKey>();
  for (const item of keys as NamedAccessKey[]) {
    const key = item.key.trim();
    if (!uniqueKeys.has(key))
      uniqueKeys.set(key, {name: item.name.trim(), key});
  }
  return Array.from(uniqueKeys.values());
}

export async function fetchKeysFromFeed(): Promise<NamedAccessKey[]> {
  const response = await fetch(KEY_FEED_URL, {
    method: 'GET',
    headers: {Accept: 'application/json'},
    cache: 'no-store',
  });
  if (!response.ok) {
    throw new Error(`Key feed returned HTTP ${response.status}.`);
  }
  return parseKeyFeedResponse(await response.json());
}
