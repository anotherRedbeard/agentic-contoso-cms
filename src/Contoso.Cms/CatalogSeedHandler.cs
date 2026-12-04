using Umbraco.Cms.Core;
using Umbraco.Cms.Core.Events;
using Umbraco.Cms.Core.Models;
using Umbraco.Cms.Core.Notifications;
using Umbraco.Cms.Core.PropertyEditors;
using Umbraco.Cms.Core.Serialization;
using Umbraco.Cms.Core.Services;
using Umbraco.Cms.Core.Strings;
using Umbraco.Cms.Infrastructure.Examine;

namespace Contoso.Cms;

public sealed class CatalogSeedHandler(
    IRuntimeState runtimeState,
    IContentTypeService contentTypes,
    IDataTypeService dataTypes,
    IContentService content,
    IShortStringHelper shortStrings,
    DataEditorCollection editors,
    IConfigurationEditorJsonSerializer configurationSerializer,
    IIndexRebuilder indexRebuilder,
    ILogger<CatalogSeedHandler> logger) : INotificationAsyncHandler<UmbracoApplicationStartedNotification>
{
    public async Task HandleAsync(UmbracoApplicationStartedNotification notification, CancellationToken cancellationToken)
    {
        if (runtimeState.Level != RuntimeLevel.Run)
        {
            return;
        }

        var product = contentTypes.Get("product");
        string[] aliases = ["productName", "sku", "description", "price", "category"];
        if (product is null || aliases.Any(alias => !product.PropertyTypeExists(alias)))
        {
            var available = (await dataTypes.GetAllAsync()).ToList();
            var text = available.First(type => type.EditorAlias == "Umbraco.TextBox");
            var textarea = available.First(type => type.EditorAlias == "Umbraco.TextArea");
            var price = available.FirstOrDefault(type => type.EditorAlias == "Umbraco.Decimal");
            if (price is null)
            {
                price = new DataType(editors.First(editor => editor.Alias == "Umbraco.Decimal"), configurationSerializer)
                {
                    Name = "Product price",
                    DatabaseType = ValueStorageType.Decimal
                };
                var priceResult = await dataTypes.CreateAsync(price, Constants.Security.SuperUserKey);
                if (!priceResult.Success)
                {
                    throw new InvalidOperationException($"Could not create product price data type: {priceResult.Status}");
                }
            }

            product ??= new ContentType(shortStrings, Constants.System.Root)
            {
                Alias = "product",
                Name = "Product",
                Icon = "icon-box",
                AllowedAsRoot = true
            };
            AddProperty(product, text, "Product name", "productName", true);
            AddProperty(product, text, "SKU", "sku", true);
            AddProperty(product, textarea, "Description", "description", false);
            AddProperty(product, price, "Price", "price", true);
            AddProperty(product, text, "Category", "category", false);
            var typeResult = product.Id == 0
                ? await contentTypes.CreateAsync(product, Constants.Security.SuperUserKey)
                : await contentTypes.UpdateAsync(product, Constants.Security.SuperUserKey);
            if (!typeResult.Success)
            {
                throw new InvalidOperationException($"Could not initialize product document type: {typeResult.Result}");
            }
        }

        Seed("11111111-1111-4111-8111-111111111111", "Trail Shelter Tent", "TRAIL-TENT",
            "A roomy two-person tent with a simple pole layout and a covered gear vestibule.", 189.50m, "Tents", true);
        Seed("22222222-2222-4222-8222-222222222222", "Ridge Day Pack", "RIDGE-PACK",
            "A compact 24-litre day pack with a padded back panel and easy-access side pockets.", 74.95m, "Backpacks", true);
        Seed("33333333-3333-4333-8333-333333333333", "Summit Sleeping Bag", "SUMMIT-BAG",
            "A three-season sleeping bag with an adjustable hood and a soft, washable liner.", 129.00m, "Sleeping bags", true);
        Seed("dddddddd-dddd-4ddd-8ddd-dddddddddddd", "Prototype Storm Tent", "DRAFT-TENT",
            "An unpublished prototype awaiting editorial review. Not part of the public catalog.", 249.00m, "Tents", false);

        // Startup publication can run before Examine's publication event handlers are attached.
        await indexRebuilder.RebuildIndexAsync("DeliveryApiContentIndex", null, false);
    }

    private void AddProperty(IContentType product, IDataType dataType, string name, string alias, bool required)
    {
        if (product.PropertyTypeExists(alias))
        {
            return;
        }

        var added = product.AddPropertyType(new PropertyType(shortStrings, dataType)
        {
            Name = name,
            Alias = alias,
            Mandatory = required
        }, "product", "Product");
        if (!added)
        {
            throw new InvalidOperationException($"Could not add product property {alias}.");
        }
    }

    private void Seed(string id, string name, string sku, string description, decimal price, string category, bool publish)
    {
        var key = Guid.Parse(id);
        // Existing editorial changes and publication decisions must survive every restart.
        if (content.GetById(key) is not null)
        {
            return;
        }

        var item = content.Create(name, Constants.System.Root, "product");
        item.Key = key;
        item.SetValue("productName", name);
        item.SetValue("sku", sku);
        item.SetValue("description", description);
        item.SetValue("price", price);
        item.SetValue("category", category);

        if (publish)
        {
            var result = content.SaveAndPublish(item, []);
            if (!result.Success)
            {
                throw new InvalidOperationException($"Could not publish sample product {sku}: {result.Result}");
            }
        }
        else
        {
            content.Save(item);
        }

        logger.LogInformation("Created sample product {Sku}; published: {Published}", sku, publish);
    }
}
