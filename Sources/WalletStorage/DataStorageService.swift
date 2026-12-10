/*
Copyright (c) 2023 European Commission

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

		http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

import Foundation
import MdocDataModel18013

/// Data storage protocol
public protocol DataStorageService: Actor {
	/// load a document credential with the specified id.
	/// If a batch of document credentials has been saved, the least used instance is loaded.
	/// For one-time credentials, after a successful non-Zero-Knowledge-Proof presentation,
	/// the caller should delete the used credential by calling `deleteDocumentCredential(id:index:)`
	/// with the returned document `keyIndex` value.
	/// For rotate-use credentials, after a successful non-Zero-Knowledge-Proof presentation,
	/// the caller should increment the usage counter for the returned document `keyIndex`
	/// (for example by calling `secureArea.updateKeyBatchInfo(id:keyIndex:)`).
	/// if no credential document is left, it returns nil
    func loadDocument(id: String, status: DocumentStatus) async throws -> Document?
	/// load document metadata from an issued document
    func loadDocumentMetadata(id: String, status: DocumentStatus) async throws -> DocMetadata?
	/// load the placeholder documents for display
	func loadDocuments(status: DocumentStatus) async throws -> [Document]?
	/// save a document and optionally a batch of documents with different corresponding private keys
	func saveDocument(_ document: Document, batch: [Document]?, allowOverwrite: Bool) async throws
	/// delete a document and the batch of credentials and keys with the specified id and status
	func deleteDocument(id: String, status: DocumentStatus) async throws
	/// delete all documents (and keys) with the specified status
	func deleteDocuments(status: DocumentStatus) async throws
	/// delete document credential at a specified index
	func deleteDocumentCredential(id: String, index: Int) async throws
}

extension DocKeyInfo {
	/// Older wallet versions could store more key counters than issued credentials.
	func credentialCount(in keyBatch: KeyBatchInfo) -> Int {
		min(max(batchSize, 0), keyBatch.batchSize)
	}

	func indexToUse(in keyBatch: KeyBatchInfo, status: DocumentStatus) -> Int? {
		var availableKeys = keyBatch
		if status == .issued {
			availableKeys.usedCounts = Array(keyBatch.usedCounts.prefix(credentialCount(in: keyBatch)))
		}
		return availableKeys.findIndexToUse()
	}
}
