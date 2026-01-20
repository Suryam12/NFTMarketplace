// SPDX-License-Identifier: MIT
pragma solidity ^0.8.9;

import "@openzeppelin/contracts/utils/Counters.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract NFTMarketplace is ERC721URIStorage, ReentrancyGuard {
    using Counters for Counters.Counter;

    Counters.Counter private _tokenIds;
    Counters.Counter private _itemsSold;

    uint256  listingPrice = 0.025 ether;
    address payable public marketplaceOwner;

    mapping(uint256 => MarketItem) private idToMarketItem;

    struct MarketItem {
        uint256 tokenId;
        address payable seller;
        address payable owner;
        uint256 price;
        bool sold;
    }

    event MarketItemCreated(
        uint256 indexed tokenId,
        address seller,
        address owner,
        uint256 price,
        bool sold
    );

    modifier onlyOwner() {
        require(msg.sender == marketplaceOwner, "Only marketplace owner");
        _;
    }

    constructor() ERC721("Metaverse Tokens", "METT") {
        marketplaceOwner = payable(msg.sender);
    }

    /* Update listing price */
    function updateListingPrice(uint256 _listingPrice)
        external
        onlyOwner
    {
        listingPrice = _listingPrice;
    }

    /* Mint token and list on marketplace */
    function createToken(string memory tokenURI, uint256 price)
        external
        payable
        returns (uint256)
    {
        require(msg.value == listingPrice, "Listing fee required");

        _tokenIds.increment();
        uint256 newTokenId = _tokenIds.current();

        _mint(msg.sender, newTokenId);
        _setTokenURI(newTokenId, tokenURI);

        _createMarketItem(newTokenId, price);
        return newTokenId;
    }

    function _createMarketItem(uint256 tokenId, uint256 price) private {
        require(price > 0, "Price must be > 0");

        idToMarketItem[tokenId] = MarketItem(
            tokenId,
            payable(msg.sender),
            payable(address(this)),
            price,
            false
        );

        _transfer(msg.sender, address(this), tokenId);

        emit MarketItemCreated(
            tokenId,
            msg.sender,
            address(this),
            price,
            false
        );
    }

    /* Resell NFT */
    function resellToken(uint256 tokenId, uint256 price)
        external
        payable
        nonReentrant
    {
        MarketItem storage item = idToMarketItem[tokenId];

        require(item.owner == msg.sender, "Not token owner");
        require(msg.value == listingPrice, "Listing fee required");

        item.sold = false;
        item.price = price;
        item.seller = payable(msg.sender);
        item.owner = payable(address(this));

        _itemsSold.decrement();
        _transfer(msg.sender, address(this), tokenId);
    }

    /* Buy NFT */
    function createMarketSale(uint256 tokenId)
        external
        payable
        nonReentrant
    {
        MarketItem storage item = idToMarketItem[tokenId];
        uint256 price = item.price;
        address payable seller = item.seller;

        require(msg.value == price, "Incorrect price");

        item.owner = payable(msg.sender);
        item.sold = true;
        item.seller = payable(address(0));

        _itemsSold.increment();
        _transfer(address(this), msg.sender, tokenId);

        // Pay marketplace owner
        (bool feeSuccess, ) = marketplaceOwner.call{value: listingPrice}("");
        require(feeSuccess, "Fee transfer failed");

        // Pay seller
        (bool sellerSuccess, ) = seller.call{value: price}("");
        require(sellerSuccess, "Seller transfer failed");
    }

    /* Fetch unsold items */
    function fetchMarketItems()
        external
        view
        returns (MarketItem[] memory)
    {
        uint256 totalItemCount = _tokenIds.current();
        uint256 unsoldCount = totalItemCount - _itemsSold.current();
        uint256 currentIndex = 0;

        MarketItem[] memory items = new MarketItem[](unsoldCount);

        for (uint256 i = 1; i <= totalItemCount; i++) {
            if (idToMarketItem[i].owner == address(this)) {
                items[currentIndex] = idToMarketItem[i];
                currentIndex++;
            }
        }
        return items;
    }

    /* Fetch NFTs owned by caller */
    function fetchMyNFTs()
        external
        view
        returns (MarketItem[] memory)
    {
        uint256 totalItemCount = _tokenIds.current();
        uint256 count = 0;

        for (uint256 i = 1; i <= totalItemCount; i++) {
            if (idToMarketItem[i].owner == msg.sender) {
                count++;
            }
        }

        MarketItem[] memory items = new MarketItem[](count);
        uint256 index = 0;

        for (uint256 i = 1; i <= totalItemCount; i++) {
            if (idToMarketItem[i].owner == msg.sender) {
                items[index] = idToMarketItem[i];
                index++;
            }
        }
        return items;
    }

    /* Fetch items listed by caller */
    function fetchItemsListed()
        external
        view
        returns (MarketItem[] memory)
    {
        uint256 totalItemCount = _tokenIds.current();
        uint256 count = 0;

        for (uint256 i = 1; i <= totalItemCount; i++) {
            if (idToMarketItem[i].seller == msg.sender) {
                count++;
            }
        }

        MarketItem[] memory items = new MarketItem[](count);
        uint256 index = 0;

        for (uint256 i = 1; i <= totalItemCount; i++) {
            if (idToMarketItem[i].seller == msg.sender) {
                items[index] = idToMarketItem[i];
                index++;
            }
        }
        return items;
    }
}


//  https://sepolia.etherscan.io/address/0xAF8e7BB97C3Bd9f11ed784b20e11F28d53eDcCD6#code
