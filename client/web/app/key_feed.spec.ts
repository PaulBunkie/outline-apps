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

import {parseKeyFeedResponse} from './key_feed';

describe('parseKeyFeedResponse', () => {
  it('accepts named static and dynamic keys and removes duplicate keys', () => {
    expect(
      parseKeyFeedResponse({
        keys: [
          {name: ' Static ', key: ' ss://static-key '},
          {name: 'Dynamic', key: 'ssconf://dynamic-key'},
          {name: 'Duplicate', key: 'ss://static-key'},
        ],
      })
    ).toEqual([
      {name: 'Static', key: 'ss://static-key'},
      {name: 'Dynamic', key: 'ssconf://dynamic-key'},
    ]);
  });

  it('rejects a missing or non-array keys value', () => {
    expect(() => parseKeyFeedResponse({})).toThrow();
    expect(() => parseKeyFeedResponse({keys: 'ss://key'})).toThrow();
    expect(parseKeyFeedResponse({keys: []})).toEqual([]);
  });

  it('rejects values that are not Outline access keys', () => {
    expect(() =>
      parseKeyFeedResponse({keys: [{name: 'Bad', key: 'https://example.com'}]})
    ).toThrow();
    expect(() => parseKeyFeedResponse({keys: [42]})).toThrow();
    expect(() =>
      parseKeyFeedResponse({keys: [{name: '', key: 'ss://key'}]})
    ).toThrow();
  });
});
