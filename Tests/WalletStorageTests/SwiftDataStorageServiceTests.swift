import Foundation
import MdocDataModel18013
import Security
import Testing
@testable import WalletStorage
import SwiftData

@Suite("SwiftData Storage Tests")
struct SwiftDataStorageServiceTests {
	
	@Test("Save and load a document")
	func saveAndLoadDocument() async throws {
		let storage = try SwiftDataStorageService(isStoredInMemoryOnly: true)
		let data = "SwiftData document".data(using: .utf8)!
		let metadata = "SwiftData metadata".data(using: .utf8)
		let document = Document(
			id: "swiftdata-doc",
			docType: "org.iso.18013.5.1.mDL",
			docDataFormat: .cbor,
			data: data,
			docKeyInfo: nil,
			createdAt: Date(),
			metadata: metadata,
			displayName: "SwiftData Document",
			status: .issued
		)
		
		try await storage.saveDocument(document, batch: nil, allowOverwrite: true)
		
		let loaded = try await storage.loadDocument(id: "swiftdata-doc", status: .issued)
		#expect(loaded?.id == "swiftdata-doc")
		#expect(loaded?.data == data)
		#expect(loaded?.metadata == metadata)
	}
	
	@Test("Legacy batches select only issued credentials", arguments: [CredentialPolicy.rotateUse, .oneTimeUse])
	func selectsOnlyIssuedCredentials(policy: CredentialPolicy) async throws {
		let area = DeletionSecureArea.shared
		SecureAreaRegistry.shared.register(secureArea: area)
		// defer { SecureAreaRegistry.shared.unregister(secureArea: area) }
		let keyStore = await area.getStorage()
		let id = UUID().uuidString
		// Index 0 is used, index 1 is unused, and index 2 has no credential.
		let keyBatch = KeyBatchInfo(keyOptions: nil, usedCounts: [1, 0, 0], credentialPolicy: policy)
		try await keyStore.writeKeyInfo(id: id, dict: [kSecValueData as String: try #require(keyBatch.toData())])
		let docKeyInfo = DocKeyInfo(secureAreaName: DeletionSecureArea.name, batchSize: 2, credentialPolicy: policy)
		let document = Document(id: id, docType: "urn:test", docDataFormat: .sdjwt, data: Data([0]),
			docKeyInfo: docKeyInfo.toData(), createdAt: nil, metadata: nil, displayName: nil, status: .issued)
		let credential = Document(id: id, docType: "urn:test", docDataFormat: .sdjwt, data: Data([1]),
			docKeyInfo: nil, createdAt: nil, metadata: nil, displayName: nil, status: .issued)
		let storage = try SwiftDataStorageService(isStoredInMemoryOnly: true)
		try await storage.saveDocument(document, batch: [document, credential], allowOverwrite: false)

		let selected = try await storage.loadDocument(id: id, status: .issued)
		#expect(selected?.keyIndex == 1)
		#expect(selected?.data == credential.data)

		_ = try await area.updateKeyBatchInfo(id: id, keyIndex: 1)
		if policy == .oneTimeUse {
			#expect(try await storage.loadDocument(id: id, status: .issued) == nil)
		} else {
			let rotated = try await storage.loadDocument(id: id, status: .issued)
			#expect(rotated?.keyIndex == 0 || rotated?.keyIndex == 1)
		}
	}

	@Test("Prevent overwrite when requested")
	func preventOverwrite() async throws {
		let storage = try SwiftDataStorageService(isStoredInMemoryOnly: true)
		let document = Document(
			id: "swiftdata-no-overwrite",
			docType: "org.iso.18013.5.1.mDL",
			docDataFormat: .cbor,
			data: Data(),
			docKeyInfo: nil,
			createdAt: Date(),
			metadata: nil,
			displayName: nil,
			status: .issued
		)
		
		try await storage.saveDocument(document, batch: nil, allowOverwrite: false)
		
		await #expect(throws: StorageError.self) {
			try await storage.saveDocument(document, batch: nil, allowOverwrite: false)
		}
	}
	
	@Test("Delete only documents with requested status")
	func deleteDocumentsWithStatus() async throws {
		let storage = try SwiftDataStorageService(isStoredInMemoryOnly: true)
		let issued = Document(
			id: "swiftdata-issued",
			docType: "org.iso.18013.5.1.mDL",
			docDataFormat: .cbor,
			data: Data(),
			docKeyInfo: nil,
			createdAt: Date(),
			metadata: nil,
			displayName: nil,
			status: .issued
		)
		let deferred = Document(
			id: "swiftdata-deferred",
			docType: "org.iso.18013.5.1.mDL",
			docDataFormat: .cbor,
			data: Data(),
			docKeyInfo: nil,
			createdAt: Date(),
			metadata: nil,
			displayName: nil,
			status: .deferred
		)
		
		try await storage.saveDocument(issued, batch: nil, allowOverwrite: true)
		try await storage.saveDocument(deferred, batch: nil, allowOverwrite: true)
		try await storage.deleteDocuments(status: .issued)
		
		#expect(try await storage.loadDocuments(status: .issued) == nil)
		#expect(try await storage.loadDocuments(status: .deferred)?.map(\.id) == ["swiftdata-deferred"])
	}
}
